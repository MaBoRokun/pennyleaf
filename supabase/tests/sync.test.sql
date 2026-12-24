begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- Two users and shorthand for acting as one of them --------------------------

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'a@example.test'),
  ('22222222-2222-2222-2222-222222222222', 'b@example.test');

create function pg_temp.act_as(p_user text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    case when p_user is null then '' else json_build_object('sub', p_user, 'role', 'authenticated')::text end,
    true);
  perform set_config('role', case when p_user is null then 'anon' else 'authenticated' end, true);
end $$;

create function pg_temp.op(p_n integer, p_type text, p_id text, p_data jsonb,
  p_base bigint default 0, p_deleted boolean default false, p_create boolean default false)
returns jsonb language sql as $$
  select jsonb_build_object('opId', ('00000000-0000-0000-0000-' || lpad(p_n::text, 12, '0')),
    'type', p_type, 'id', p_id, 'base', p_base, 'deleted', p_deleted, 'create', p_create,
    'data', p_data)
$$;

create function pg_temp.push(variadic p_ops jsonb[]) returns jsonb language sql as $$
  select public.sync_push(1, to_jsonb(p_ops)) -> 'results'
$$;

create function pg_temp.account(p_name text default 'Cash') returns jsonb language sql as $$
  select jsonb_build_object('name', p_name, 'type', 'cash', 'currency', 'UAH',
    'openingMinor', 0, 'icon', 'wallet', 'color', 0, 'sortOrder', 0, 'archived', false)
$$;

create function pg_temp.category(p_name text default 'Food') returns jsonb language sql as $$
  select jsonb_build_object('name', p_name, 'kind', 'expense', 'parentId', null,
    'icon', 'food', 'color', 0, 'sortOrder', 0)
$$;

create function pg_temp.entry(p_changes jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('kind', 'expense', 'date', '2026-02-28', 'accountId', 'acc',
    'minor', -100, 'toAccountId', null, 'toMinor', null,
    'splits', jsonb_build_array(jsonb_build_object('categoryId', 'food', 'minor', -100)),
    'payee', '', 'note', '', 'tags', '[]'::jsonb, 'ruleId', null, 'createdAt', 1) || p_changes
$$;

-- Structure -------------------------------------------------------------------

select is(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  0, 'row level security is on for every public table');
select is(
  (select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.proname !~ '^_'
      and not coalesce(p.proconfig::text like '%search_path=%', false)
      and p.proname in ('sync_push', 'sync_pull', 'delete_account', 'check_schema',
        'check_record', 'check_transaction', 'owns')),
  0, 'every function fixes its search path');
select is(
  (select string_agg(p.proname, ',' order by p.proname) from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
      and p.proname in ('sync_push', 'sync_pull', 'delete_account')),
  null, 'anonymous visitors may execute nothing');

-- Anonymous visitors ----------------------------------------------------------

select pg_temp.act_as(null);
select throws_ok('select * from public.sync_records', '42501', null, 'anon cannot read records');
select throws_ok('select * from public.sync_state', '42501', null, 'anon cannot read state');
select throws_ok('select * from public.sync_operations', '42501', null, 'anon cannot read operations');
select throws_ok('select public.sync_push(1, ''[]'')', '42501', null, 'anon cannot push');
select throws_ok('select public.sync_pull(1, 0)', '42501', null, 'anon cannot pull');
select throws_ok('select public.delete_account()', '42501', null, 'anon cannot delete an account');
set local role postgres;

-- The owner ---------------------------------------------------------------------

select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select is(
  pg_temp.push(
    pg_temp.op(1, 'account', 'acc', pg_temp.account()),
    pg_temp.op(2, 'category', 'food', pg_temp.category()),
    pg_temp.op(3, 'transaction', 't1', pg_temp.entry())) -> 2 ->> 'revision',
  '3', 'operations get consecutive revisions');
select is(
  jsonb_path_query_array(public.sync_pull(1, 1) -> 'records', '$[*].id'),
  '["food", "t1"]', 'pull returns what is after a revision, in order');
select is(public.sync_pull(1, 0, 2) -> 'more', 'true', 'pull says when there is more');
select is(public.sync_pull(1, 3) -> 'more', 'false', 'pull says when there is nothing left');

select is(
  pg_temp.push(pg_temp.op(3, 'transaction', 't1', pg_temp.entry('{"note": "again"}'))) -> 0 ->> 'revision',
  '3', 'a repeated operation returns its first answer');
select is(
  (select data ->> 'note' from public.sync_records where id = 't1'),
  '', 'and changes nothing');

select throws_ok($$insert into public.sync_records values
  ('11111111-1111-1111-1111-111111111111', 'setting', 'x', 99, false, '{}')$$,
  '42501', null, 'the owner cannot write records directly');
select throws_ok($$update public.sync_records set deleted = true$$,
  '42501', null, 'the owner cannot update records directly');
select throws_ok($$delete from public.sync_records$$,
  '42501', null, 'the owner cannot delete records directly');
select throws_ok($$update public.sync_state set revision = 0$$,
  '42501', null, 'the owner cannot change the revision');
select throws_ok('select * from public.sync_operations', '42501', null, 'operations stay internal');
select throws_ok($$select private.check_record(auth.uid(), 'setting', 'x', '{}')$$,
  '42501', null, 'internal functions stay internal');

-- Conflicts ---------------------------------------------------------------------

select is(
  pg_temp.push(pg_temp.op(4, 'account', 'acc', pg_temp.account('Wallet'), 1)) -> 0,
  '{"opId": "00000000-0000-0000-0000-000000000004", "status": "applied", "revision": 4}',
  'an edit of the latest version overwrites nothing');
select is(
  pg_temp.push(pg_temp.op(5, 'account', 'acc', pg_temp.account('Purse'), 1)) -> 0 -> 'overwritten' ->> 'name',
  'Wallet', 'a later edit wins and returns the version that lost');
select is(
  pg_temp.push(pg_temp.op(6, 'transaction', 't1', pg_temp.entry(), 3, true)) -> 0 ->> 'status',
  'applied', 'a deletion is stored');
select is(
  pg_temp.push(pg_temp.op(7, 'transaction', 't1', pg_temp.entry('{"note": "late"}'), 3)) -> 0 ->> 'status',
  'deleted', 'a deletion wins over an edit that did not know about it');
select is(
  pg_temp.push(pg_temp.op(8, 'transaction', 't1', pg_temp.entry('{"note": "back"}'), 6)) -> 0 ->> 'status',
  'applied', 'an undo that knows about the deletion works');
select is(
  pg_temp.push(pg_temp.op(9, 'transaction', 't1', pg_temp.entry(), 3, true)) -> 0 -> 'overwritten' ->> 'note',
  'back', 'a deletion returns the edit that it removed');
select is(
  pg_temp.push(pg_temp.op(10, 'transaction', 't1', pg_temp.entry(), 0, false, true)) -> 0 ->> 'status',
  'exists', 'a generated entry never replaces an existing or deleted one');

-- Checks ------------------------------------------------------------------------

create function pg_temp.reason(p_type text, p_id text, p_data jsonb) returns text language sql as $$
  select pg_temp.push(pg_temp.op(999, p_type, p_id, p_data)) -> 0 ->> 'reason'
$$;
select is(pg_temp.reason('transaction', 't2', pg_temp.entry(c.changes)), c.expected, c.name)
from (values
  ('zero amount', '{"minor": 0}'::jsonb, 'zero_amount'),
  ('too large', '{"minor": -1000000000000}', 'invalid_fields'),
  ('fraction', '{"minor": -1.5}', 'invalid_fields'),
  ('amount as text', '{"minor": "-100"}', 'invalid_fields'),
  ('impossible date', '{"date": "2026-02-30"}', 'invalid_fields'),
  ('long payee', jsonb_build_object('payee', repeat('x', 121)), 'invalid_fields'),
  ('empty tag', '{"tags": [""]}', 'invalid_tags'),
  ('split mismatch', '{"splits": [{"categoryId": "food", "minor": -99}]}', 'invalid_splits'),
  ('split signs', '{"splits": [{"categoryId": "food", "minor": -200}, {"categoryId": "food", "minor": 100}]}', 'invalid_splits'),
  ('no split', '{"splits": []}', 'invalid_splits'),
  ('unknown category', '{"splits": [{"categoryId": "nope", "minor": -100}]}', 'missing_reference'),
  ('unknown account', '{"accountId": "nope"}', 'missing_reference'),
  ('unknown rule', '{"ruleId": "nope"}', 'missing_reference'),
  ('transfer to itself', '{"kind": "transfer", "splits": [], "toAccountId": "acc", "toMinor": 100}', 'invalid_transfer'),
  ('receiver on an expense', '{"toAccountId": "acc"}', 'invalid_transfer'),
  ('unknown kind', '{"kind": "gift"}', 'invalid_fields')
) c(name, changes, expected);
select is(pg_temp.reason('account', 'a2', pg_temp.account() || '{"currency": "XXX"}'), 'invalid_fields', 'unknown currency');
select is(pg_temp.reason('account', 'a2', pg_temp.account('')), 'invalid_fields', 'empty name');
select is(pg_temp.reason('account', 'a/2', pg_temp.account()), 'invalid_id', 'bad ID');
select is(pg_temp.reason('note', 'a2', '{}'), 'unknown_type', 'unknown type');
select is(pg_temp.reason('setting', 'a2', '[]'), 'invalid_fields', 'data that is not an object');
select is(pg_temp.reason('budget', 'b', '{"currency": "UAH", "rollover": false, "limits": [{"from": "2026-01-01", "minor": -1}]}'),
  'invalid_fields', 'negative limit');
select is(pg_temp.reason('rate', 'r', '{"from": "USD", "to": "USD", "date": "2026-01-01", "value": 1, "scale": 0}'),
  'invalid_fields', 'rate to the same currency');
select is(pg_temp.reason('rule', 'r', jsonb_build_object('frequency', 'monthly', 'interval', 0, 'start', '2026-01-01',
  'until', null, 'count', null, 'automatic', true, 'activeFrom', '2026-01-01', 'template', pg_temp.entry())),
  'invalid_fields', 'interval of zero');
select is(
  pg_temp.push(pg_temp.op(20, 'rule', 'r', jsonb_build_object('frequency', 'monthly', 'interval', 1,
    'start', '2026-01-01', 'until', null, 'count', null, 'automatic', true, 'activeFrom', '2026-01-01',
    'template', pg_temp.entry()))) -> 0 ->> 'status', 'applied', 'a valid rule is stored');
select throws_ok($$select public.sync_push(1, (select jsonb_agg(1) from generate_series(1, 501)))$$,
  '22023', 'invalid_batch', 'large batches are refused');
select throws_ok('select public.sync_push(1, null)', '22023', 'invalid_batch', 'a missing batch is refused');

-- Versions ------------------------------------------------------------------------

select throws_ok('select public.sync_push(0, ''[]'')', 'P0001', 'update_app', 'old clients cannot push');
select throws_ok('select public.sync_pull(0, 0)', 'P0001', 'update_app', 'old clients cannot pull');
select throws_ok('select public.sync_push(2, ''[]'')', 'P0001', 'update_server', 'newer clients wait for the server');

-- Another user ----------------------------------------------------------------------

set local role postgres;
select pg_temp.act_as('22222222-2222-2222-2222-222222222222');
select is((select count(*)::int from public.sync_records), 0, 'another user sees no records');
select is((select count(*)::int from public.sync_state), 0, 'another user sees no state');
select is(public.sync_pull(1, 0) -> 'records', '[]', 'another user pulls nothing');
select is(pg_temp.reason('transaction', 'x', pg_temp.entry()), 'missing_reference',
  'records of another user cannot be referenced');
select is(
  pg_temp.push(pg_temp.op(1, 'account', 'acc',
    pg_temp.account('Mine') || '{"user_id": "11111111-1111-1111-1111-111111111111"}')) -> 0 ->> 'revision',
  '1', 'a forged user_id is only data, and operation IDs are per user');
set local role postgres;
select is(
  (select data ->> 'name' from public.sync_records
    where user_id = '11111111-1111-1111-1111-111111111111' and id = 'acc'),
  'Purse', 'the first user keeps their record');

-- Account deletion ------------------------------------------------------------------

select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select lives_ok('select public.delete_account()', 'a user can delete their account');
set local role postgres;
select is((select count(*)::int from auth.users where id = '11111111-1111-1111-1111-111111111111'), 0, 'the user is gone');
select is(
  (select count(*)::int from public.sync_records where user_id = '11111111-1111-1111-1111-111111111111')
  + (select count(*)::int from public.sync_operations where user_id = '11111111-1111-1111-1111-111111111111')
  + (select count(*)::int from public.sync_state where user_id = '11111111-1111-1111-1111-111111111111'),
  0, 'and so is all of their data');
select is((select count(*)::int from public.sync_records), 1, 'other users keep theirs');

select * from finish();
rollback;
