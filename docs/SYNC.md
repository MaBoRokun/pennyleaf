# Sync

Sync is optional. It exists only in builds that were given the address of a
Supabase project. The client is `lib/data/sync/sync_engine.dart`, the server is
`supabase/migrations/`. Screens never wait for either.

## Data on the server

| Table | Content |
|---|---|
| `sync_records` | One row per record: type, ID, revision, deleted flag, JSON |
| `sync_state` | The latest revision of each user |
| `sync_operations` | Answers to finished operations, for repeated requests |

A revision is a number that counts up for each user. It is given out while the
user's row in `sync_state` is locked, so revisions become visible in the order in
which they were given out. "Everything after revision N" can therefore not miss a
row. Timestamps or a shared sequence could, because transactions may commit out
of order.

## Push

Each local change writes the row and an outbox entry in the same transaction.
Several edits of one record share one unsent entry.

```mermaid
sequenceDiagram
  participant U as Screen
  participant D as Local database
  participant E as Sync engine
  participant S as sync_push
  U->>D: save entry + outbox entry (one transaction)
  D-->>U: list updates at once
  E->>D: freeze the oldest entry of each record, parents first
  E->>S: operations with IDs
  S->>S: lock user row, check, give revisions, store answers
  S-->>E: one result per operation
  E->>D: save revisions, remove entries (one transaction)
```

An entry is frozen before it is sent: its ID and content no longer change. If
the answer is lost, the same operation is sent again and the server returns the
stored answer. An edit made meanwhile gets its own entry and is sent later.

Results:

| Status | Meaning | What the device does |
|---|---|---|
| `applied` | Stored. `overwritten` is the version that lost, if any | Logs the lost version |
| `deleted` | Another device deleted the record meanwhile | Accepts the deletion, logs its own edit |
| `exists` | A generated record is there already | Takes the server's version |
| `invalid` | Refused by a check | Keeps the entry and shows it; tries again with a new ID |

## Pull

The device asks for everything after its cursor, in pages. A record is skipped
if it has an unsent local change: that change is pushed first, and the server
then reports which version lost. A record whose parent is missing is kept in
`sync_deferred` until the parent arrives.

## Conflicts

The later write that the server accepts wins, per record. Clocks play no part.

```mermaid
sequenceDiagram
  participant A as Phone
  participant S as Server
  participant B as Tablet
  Note over A,B: both know revision 7 of an entry
  A->>S: payee "Bakery", based on 7
  S-->>A: applied, revision 8
  B->>S: payee "Baker", based on 7
  S-->>B: applied, revision 9, overwritten "Bakery"
  B->>B: "Bakery" goes to the conflict log
  A->>S: anything after 8?
  S-->>A: revision 9, "Baker"
```

The conflict log is on the device whose push replaced or lost something:
Settings, Sync, Conflicts. A version can be restored from there, which makes it
a normal new edit.

- **Deletion against edit**: the deletion wins, the edit goes to the log. An edit
  that already knew about the deletion, such as undo, is allowed.
- **Generated records** (default categories, first settings, recurring entries)
  never replace anything on the server. Two devices that create the same rent
  entry end up with one, and an edited or deleted one stays edited or deleted.
- **An entry on an account that was deleted elsewhere** is kept. It shows the
  account as deleted.

## When it runs

At the start, when the app comes to the front, three seconds after a change, and
on request. Failures are repeated after 5 seconds, then 10, 20 and so on up to 15
minutes, with a random part. There is no background service.

A newer data format stops sync with "Update the app". Local data stays usable.

## Accounts and files

Each account has its own database file, and so has local data. Signing in offers
to copy local data into the account; the account is fetched first, so nothing
newer is replaced. Signing out asks whether to keep the file. The engine only runs
while the signed-in user owns the open file, so data cannot reach another account.

## Tests

- `test/sync/engine_test.dart`: single situations.
- `test/sync/simulation_test.dart`: three devices make random changes, also in
  the middle of a sync, over a connection that loses, repeats and delays
  messages. Afterwards all devices and the server must hold the same data, and
  each version that lost must be in a conflict log.
- `supabase/tests/sync.test.sql`: access rules and checks in the database.
- `test/sync_server`: the real client library against a real server.

## Known limits

- Whole records are compared, not fields. Two devices that change different
  fields of one entry produce a conflict.
- The server can read the data. There is no end-to-end encryption.
- Answers are kept for 180 days. An operation repeated later than that is stored
  again as a new write, and the version it replaces goes to the conflict log.
- The conflict log is not synced. Look on the device that lost or replaced
  something.
- Restoring a backup into an account sends every record of the backup.
