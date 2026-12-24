-- Storage and rules for optional sync. docs/SYNC.md explains the protocol.
--
-- Clients never write tables. They call sync_push, which takes the user from
-- the session, checks every value, and gives each write the user's next
-- revision number while holding a lock on the user's row.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- Tables ---------------------------------------------------------------------

create table public.sync_state (
  user_id uuid primary key references auth.users (id) on delete cascade,
  revision bigint not null default 0,
  -- Highest data format that any device of this user has written.
  schema_version integer not null default 1
);

create table public.sync_records (
  user_id uuid not null references auth.users (id) on delete cascade,
  type text not null check (
    type in ('setting', 'account', 'category', 'rate', 'budget', 'rule', 'transaction')
  ),
  id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  revision bigint not null check (revision > 0),
  deleted boolean not null,
  data jsonb not null check (jsonb_typeof(data) = 'object'),
  primary key (user_id, type, id)
);

-- Pull reads "everything after revision N" in this order.
create unique index sync_records_revision on public.sync_records (user_id, revision);

-- Results of finished operations. A client that lost the response sends the
-- same operation again and gets the same answer.
create table public.sync_operations (
  user_id uuid not null references auth.users (id) on delete cascade,
  operation_id uuid not null,
  result jsonb not null,
  created_at timestamptz not null default now(),
  primary key (user_id, operation_id)
);

create index sync_operations_age on public.sync_operations (user_id, created_at);

-- Access: nothing by default, then only reading the user's own records --------

alter table public.sync_state enable row level security;
alter table public.sync_records enable row level security;
alter table public.sync_operations enable row level security;
alter table public.sync_state force row level security;
alter table public.sync_records force row level security;
alter table public.sync_operations force row level security;

revoke all on public.sync_state, public.sync_records, public.sync_operations
  from public, anon, authenticated;
grant select on public.sync_state, public.sync_records to authenticated;

create policy "read own state" on public.sync_state
  for select to authenticated using (user_id = (select auth.uid()));
create policy "read own records" on public.sync_records
  for select to authenticated using (user_id = (select auth.uid()));

-- Checks ---------------------------------------------------------------------

create function private.schema_version() returns integer
language sql immutable set search_path = '' as 'select 1';

create function private.max_amount() returns bigint
language sql immutable set search_path = '' as 'select 999999999999';

create function private.is_currency(p_value jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value) = 'string' and (p_value #>> '{}') = any (
    regexp_split_to_array(trim('
    AED AFN ALL AMD AOA ARS AUD AWG AZN BAM BBD BDT BHD BIF BMD BND
    BOB BRL BSD BTN BWP BYN BZD CAD CDF CHF CLP CNY COP CRC CUP CVE
    CZK DJF DKK DOP DZD EGP ERN ETB EUR FJD FKP GBP GEL GHS GIP GMD
    GNF GTQ GYD HKD HNL HTG HUF IDR ILS INR IQD IRR ISK JMD JOD JPY
    KES KGS KHR KMF KPW KRW KWD KYD KZT LAK LBP LKR LRD LSL LYD MAD
    MDL MGA MKD MMK MNT MOP MRU MUR MVR MWK MXN MYR MZN NAD NGN NIO
    NOK NPR NZD OMR PAB PEN PGK PHP PKR PLN PYG QAR RON RSD RUB RWF
    SAR SBD SCR SDG SEK SGD SHP SLE SOS SRD SSP STN SVC SYP SZL THB
    TJS TMT TND TOP TRY TTD TWD TZS UAH UGX USD UYU UZS VES VND VUV
    WST XAF XCD XOF XPF YER ZAR ZMW
    '), '\s+')), false)
$$;

create function private.is_int(p_value jsonb, p_min bigint, p_max bigint) returns boolean
language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value) = 'number' then
    (p_value #>> '{}')::numeric = trunc((p_value #>> '{}')::numeric)
    and (p_value #>> '{}')::numeric between p_min and p_max
  else false end
$$;

create function private.is_text(p_value jsonb, p_min integer, p_max integer) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value) = 'string'
    and char_length(p_value #>> '{}') between p_min and p_max, false)
$$;

create function private.is_bool(p_value jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value) = 'boolean', false)
$$;

create function private.is_one_of(p_value jsonb, variadic p_options text[]) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value) = 'string' and (p_value #>> '{}') = any (p_options), false)
$$;

create function private.is_date(p_value jsonb) returns boolean
language plpgsql immutable set search_path = '' as $$
declare
  v_text text := p_value #>> '{}';
begin
  if jsonb_typeof(p_value) is distinct from 'string' or v_text !~ '^\d{4}-\d{2}-\d{2}$' then
    return false;
  end if;
  return make_date(substr(v_text, 1, 4)::int, substr(v_text, 6, 2)::int, substr(v_text, 9, 2)::int)
    is not null;
exception when others then
  return false;
end
$$;

-- JSON null and a missing key both mean "not set".
create function private.is_unset(p_value jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select p_value is null or jsonb_typeof(p_value) = 'null'
$$;

-- Whether the user owns a record of this type. Deleted ones count: an entry
-- may arrive after its account was deleted on another device.
create function private.owns(p_user uuid, p_type text, p_id jsonb) returns boolean
language sql stable set search_path = '' as $$
  select jsonb_typeof(p_id) = 'string' and exists (
    select 1 from public.sync_records r
    where r.user_id = p_user and r.type = p_type and r.id = p_id #>> '{}')
$$;

create function private.check_transaction(p_user uuid, d jsonb) returns text
language plpgsql stable set search_path = '' as $$
declare
  v_max bigint := private.max_amount();
  v_kind text := d ->> 'kind';
  v_minor numeric;
  v_sum numeric := 0;
  v_part jsonb;
begin
  if not private.is_one_of(d -> 'kind', 'expense', 'income', 'transfer', 'adjustment')
    or not private.is_date(d -> 'date')
    or not private.is_int(d -> 'minor', -v_max, v_max)
    or not private.is_int(d -> 'createdAt', 0, 9007199254740991)
    or not private.is_text(d -> 'payee', 0, 120)
    or not private.is_text(d -> 'note', 0, 1000)
    or jsonb_typeof(d -> 'tags') is distinct from 'array'
    or jsonb_array_length(d -> 'tags') > 20
    or jsonb_typeof(d -> 'splits') is distinct from 'array'
    or jsonb_array_length(d -> 'splits') > 50 then
    return 'invalid_fields';
  end if;
  if exists (select 1 from jsonb_array_elements(d -> 'tags') t(v)
             where not private.is_text(t.v, 1, 40)) then
    return 'invalid_tags';
  end if;
  v_minor := (d ->> 'minor')::numeric;
  if v_minor = 0 then
    return 'zero_amount';
  end if;

  if v_kind = 'transfer' then
    if not private.is_int(d -> 'toMinor', 1, v_max) or v_minor > 0
      or private.is_unset(d -> 'toAccountId') or d ->> 'toAccountId' = d ->> 'accountId'
      or jsonb_array_length(d -> 'splits') > 0 then
      return 'invalid_transfer';
    end if;
  elsif not private.is_unset(d -> 'toAccountId') or not private.is_unset(d -> 'toMinor') then
    return 'invalid_transfer';
  end if;

  if v_kind = 'adjustment' and jsonb_array_length(d -> 'splits') > 0 then
    return 'invalid_splits';
  end if;
  if v_kind in ('expense', 'income') then
    for v_part in select value from jsonb_array_elements(d -> 'splits') loop
      if not private.is_int(v_part -> 'minor', -v_max, v_max)
        or sign((v_part ->> 'minor')::numeric) <> sign(v_minor) then
        return 'invalid_splits';
      end if;
      if not private.owns(p_user, 'category', v_part -> 'categoryId') then
        return 'missing_reference';
      end if;
      v_sum := v_sum + (v_part ->> 'minor')::numeric;
    end loop;
    if v_sum <> v_minor then
      return 'invalid_splits';
    end if;
  end if;

  if not private.owns(p_user, 'account', d -> 'accountId')
    or (v_kind = 'transfer' and not private.owns(p_user, 'account', d -> 'toAccountId'))
    or (not private.is_unset(d -> 'ruleId') and not private.owns(p_user, 'rule', d -> 'ruleId')) then
    return 'missing_reference';
  end if;
  return null;
end
$$;

-- Null when the record is acceptable, otherwise a short reason.
create function private.check_record(p_user uuid, p_type text, p_id text, d jsonb) returns text
language plpgsql stable set search_path = '' as $$
declare
  v_max bigint := private.max_amount();
  v_limit jsonb;
begin
  if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text) > 65536 then
    return 'invalid_fields';
  end if;
  case p_type
    when 'setting' then
      if not private.is_text(d -> 'value', 0, 200) then
        return 'invalid_fields';
      end if;
    when 'account' then
      if not private.is_text(d -> 'name', 1, 80)
        or not private.is_one_of(d -> 'type', 'cash', 'card', 'savings', 'credit')
        or not private.is_currency(d -> 'currency')
        or not private.is_int(d -> 'openingMinor', -v_max, v_max)
        or not private.is_text(d -> 'icon', 1, 40)
        or not private.is_int(d -> 'color', 0, 99)
        or not private.is_int(d -> 'sortOrder', 0, 1000000)
        or not private.is_bool(d -> 'archived') then
        return 'invalid_fields';
      end if;
    when 'category' then
      if not private.is_text(d -> 'name', 1, 80)
        or not private.is_one_of(d -> 'kind', 'expense', 'income')
        or not private.is_text(d -> 'icon', 1, 40)
        or not private.is_int(d -> 'color', 0, 99)
        or not private.is_int(d -> 'sortOrder', 0, 1000000)
        or d ->> 'parentId' = p_id then
        return 'invalid_fields';
      end if;
      if not private.is_unset(d -> 'parentId')
        and not private.owns(p_user, 'category', d -> 'parentId') then
        return 'missing_reference';
      end if;
    when 'rate' then
      if not private.is_currency(d -> 'from') or not private.is_currency(d -> 'to')
        or d ->> 'from' = d ->> 'to'
        or not private.is_date(d -> 'date')
        or not private.is_int(d -> 'value', 1, v_max)
        or not private.is_int(d -> 'scale', 0, 10) then
        return 'invalid_fields';
      end if;
    when 'budget' then
      if not private.is_currency(d -> 'currency')
        or not private.is_bool(d -> 'rollover')
        or jsonb_typeof(d -> 'limits') is distinct from 'array'
        or jsonb_array_length(d -> 'limits') > 600 then
        return 'invalid_fields';
      end if;
      for v_limit in select value from jsonb_array_elements(d -> 'limits') loop
        if not private.is_date(v_limit -> 'from')
          or not private.is_int(v_limit -> 'minor', 0, v_max) then
          return 'invalid_fields';
        end if;
      end loop;
      if not private.is_unset(d -> 'categoryId')
        and not private.owns(p_user, 'category', d -> 'categoryId') then
        return 'missing_reference';
      end if;
    when 'rule' then
      if not private.is_one_of(d -> 'frequency', 'daily', 'weekly', 'monthly', 'yearly')
        or not private.is_int(d -> 'interval', 1, 999)
        or not private.is_date(d -> 'start')
        or not (private.is_unset(d -> 'until') or private.is_date(d -> 'until'))
        or not (private.is_unset(d -> 'count') or private.is_int(d -> 'count', 1, 100000))
        or not private.is_bool(d -> 'automatic')
        or not private.is_date(d -> 'activeFrom')
        or jsonb_typeof(d -> 'template') is distinct from 'object' then
        return 'invalid_fields';
      end if;
      return private.check_transaction(p_user, d -> 'template');
    when 'transaction' then
      return private.check_transaction(p_user, d);
    else
      return 'unknown_type';
  end case;
  return null;
end
$$;

-- Push -----------------------------------------------------------------------

-- Takes operations {opId, type, id, base, create, deleted, data} in order and
-- returns one result for each:
--   applied  stored as revision "revision". "overwritten" holds the version
--            that another device wrote after "base", for the conflict log.
--   deleted  another device deleted the record meanwhile, and deletion wins.
--   exists   a generated record was already created by another device.
--   invalid  refused by a check; "reason" says which one.
create function public.sync_push(p_schema integer, p_operations jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := auth.uid();
  v_state public.sync_state;
  v_op jsonb;
  v_op_id uuid;
  v_result jsonb;
  v_results jsonb := '[]';
  v_current public.sync_records;
  v_reason text;
  v_deleted boolean;
begin
  if v_user is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if jsonb_typeof(p_operations) is distinct from 'array'
    or jsonb_array_length(p_operations) > 500 then
    raise exception 'invalid_batch' using errcode = '22023';
  end if;

  insert into public.sync_state (user_id) values (v_user) on conflict do nothing;
  -- Everyone who writes for this user waits here, so revisions become visible
  -- in the order in which they were given out.
  select * into v_state from public.sync_state where user_id = v_user for update;
  perform private.check_schema(p_schema, v_state.schema_version);

  for v_op in select value from jsonb_array_elements(p_operations) loop
    v_op_id := (v_op ->> 'opId')::uuid;
    select o.result into v_result from public.sync_operations o
      where o.user_id = v_user and o.operation_id = v_op_id;
    if found then
      v_results := v_results || v_result;
      continue;
    end if;

    v_deleted := coalesce((v_op ->> 'deleted')::boolean, false);
    v_reason := case
      when coalesce(v_op ->> 'id', '') !~ '^[A-Za-z0-9_-]{1,64}$' then 'invalid_id'
      else private.check_record(v_user, v_op ->> 'type', v_op ->> 'id', v_op -> 'data')
    end;
    if v_reason is not null then
      -- Not remembered: the same operation may succeed once a parent arrived.
      v_results := v_results || jsonb_build_object(
        'opId', v_op_id, 'status', 'invalid', 'reason', v_reason);
      continue;
    end if;

    select * into v_current from public.sync_records r
      where r.user_id = v_user and r.type = v_op ->> 'type' and r.id = v_op ->> 'id';

    if found and coalesce((v_op ->> 'create')::boolean, false) then
      v_result := jsonb_build_object('opId', v_op_id, 'status', 'exists',
        'revision', v_current.revision, 'deleted', v_current.deleted, 'data', v_current.data);
    elsif v_current.deleted and not v_deleted
      and v_current.revision > coalesce((v_op ->> 'base')::bigint, 0) then
      v_result := jsonb_build_object('opId', v_op_id, 'status', 'deleted',
        'revision', v_current.revision, 'deleted', true, 'data', v_current.data);
    else
      v_state.revision := v_state.revision + 1;
      insert into public.sync_records (user_id, type, id, revision, deleted, data)
        values (v_user, v_op ->> 'type', v_op ->> 'id', v_state.revision, v_deleted, v_op -> 'data')
        on conflict (user_id, type, id) do update
          set revision = excluded.revision, deleted = excluded.deleted, data = excluded.data;
      v_result := jsonb_build_object('opId', v_op_id, 'status', 'applied',
        'revision', v_state.revision);
      if v_current.revision > coalesce((v_op ->> 'base')::bigint, 0)
        and not v_current.deleted
        and (v_deleted or v_current.data <> v_op -> 'data') then
        v_result := v_result || jsonb_build_object('overwritten', v_current.data);
      end if;
    end if;

    insert into public.sync_operations (user_id, operation_id, result)
      values (v_user, v_op_id, v_result);
    v_results := v_results || v_result;
  end loop;

  update public.sync_state set
    revision = v_state.revision,
    schema_version = greatest(schema_version, p_schema)
    where user_id = v_user;
  -- Long after any device could still be waiting for an answer.
  delete from public.sync_operations
    where user_id = v_user and created_at < now() - interval '180 days';
  return jsonb_build_object('results', v_results, 'revision', v_state.revision);
end
$$;

create function private.check_schema(p_client integer, p_data integer) returns void
language plpgsql immutable set search_path = '' as $$
begin
  if p_client is null or p_client < p_data then
    raise exception 'update_app' using errcode = 'P0001';
  end if;
  if p_client > private.schema_version() then
    raise exception 'update_server' using errcode = 'P0001';
  end if;
end
$$;

-- Pull -----------------------------------------------------------------------

-- Everything after revision p_after in revision order. It runs with the rights
-- of the caller, so row level security applies here as well.
create function public.sync_pull(p_schema integer, p_after bigint, p_limit integer default 500)
returns jsonb
language plpgsql stable security invoker set search_path = '' as $$
declare
  v_state public.sync_state;
  v_records jsonb;
  v_limit integer := least(greatest(coalesce(p_limit, 500), 1), 1000);
begin
  if auth.uid() is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into v_state from public.sync_state where user_id = auth.uid();
  perform private.check_schema(p_schema, coalesce(v_state.schema_version, 1));
  select coalesce(jsonb_agg(jsonb_build_object('type', r.type, 'id', r.id,
      'revision', r.revision, 'deleted', r.deleted, 'data', r.data) order by r.revision), '[]')
    into v_records
    from (select * from public.sync_records
          where user_id = auth.uid() and revision > p_after
          order by revision limit v_limit) r;
  return jsonb_build_object('records', v_records,
    'more', jsonb_array_length(v_records) = v_limit);
end
$$;

-- Account deletion -------------------------------------------------------------

-- Removes the user and, through the foreign keys, all of their data.
create function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  delete from auth.users where id = auth.uid();
end
$$;

-- Execute rights -------------------------------------------------------------

revoke all on all functions in schema private from public, anon, authenticated;
revoke all on function public.sync_push(integer, jsonb) from public, anon;
revoke all on function public.sync_pull(integer, bigint, integer) from public, anon;
revoke all on function public.delete_account() from public, anon;
grant execute on function public.sync_push(integer, jsonb) to authenticated;
grant execute on function public.sync_pull(integer, bigint, integer) to authenticated;
grant execute on function public.delete_account() to authenticated;
-- sync_pull runs as the caller and needs this one check.
grant usage on schema private to authenticated;
grant execute on function private.check_schema(integer, integer) to authenticated;
grant execute on function private.schema_version() to authenticated;
