# Decisions

Each entry: what, why, and what was rejected.

## Versions

Resolved and built together on 24 December 2026 with Flutter 3.50.4 and Dart
3.14.4. `pubspec.yaml` pins exact versions, `pubspec.lock` holds the rest.

| Package | Version | Package | Version |
|---|---|---|---|
| material_ui | 1.14.0 | supabase_flutter | 2.18.6 |
| flutter_riverpod | 3.5.0 | flutter_secure_storage | 11.2.0 |
| go_router | 18.2.1 | local_auth | 3.0.4 |
| drift, drift_dev | 2.36.0 | flutter_local_notifications | 23.2.0 |
| sqlite3 | 3.9.4 | file_picker | 13.6.3 |
| cryptography | 2.9.0 | share_plus | 13.3.1 |

Android: AGP 9.3.1, Gradle 9.5.0, compileSdk 37 because the notification plugin
needs it. `android.builtInKotlin=false` is what the Flutter 3.50 template sets.

## Suggested packages that are not used

- `drift_flutter`: opening the database here has to tell a lost key from a damaged
  file, so `lib/data/open_database.dart` opens it directly.
- `csv`: see below.
- `mocktail`: small fakes were enough.
- `cupertino_ui`: the adaptive dialogs and switches of `material_ui` cover what
  the app needs.
- `http` is an addition, already used by Supabase. The app needs its error type.

## Encryption with SQLite3 Multiple Ciphers

`sqlite3` 3.x downloads a build with encryption when `pubspec.yaml` asks for
`source: sqlite3mc`. The key is random, so it is used directly (`raw:`) without a
slow password function. Rejected: `sqlcipher_flutter_libs`, which is at end of
life.

## Signed amounts, and a refund is an expense

`minor` is the effect on the account. Balances are then a plain sum, and a refund
lowers spending. Rejected: positive amounts with a type, because every sum would
need a condition, and refunds as income, because reports would be wrong.

## A transfer is one row

Both accounts and amounts are in one record. Rejected: two linked entries, which
could lose each other during sync.

## Money leaving a deleted account

Deleting an account with its entries turns the other side of its transfers into
adjustments. Rejected: deleting transfers completely, because balances of other
accounts would change.

## Future entries count at once

An entry with a later date is part of the balance. Rejected: a balance "as of
today", because the total would change at midnight without any new entry.

## Two default categories never clash

Default categories have fixed IDs like `food`. Two devices that set up
separately end up with one set. Rejected: random IDs, which would double them.

## CSV without a package

The parser has about 50 lines and knows the line number of each row, which the
error report needs. Rejected: the `csv` package, which does not report lines.

## Argon2id for backups

It comes from the maintained `cryptography` package with the values that OWASP
recommends. Guessing passwords is expensive on graphics cards, because every guess
needs memory. Rejected: PBKDF2 with the 600,000 rounds that OWASP recommends. In
Dart it took about twelve seconds on the emulator. Browsers have it built in, but
the web is only a demo.

## Goldens on Windows

Pictures differ between systems, so one platform makes and compares them. That is
Windows and not Linux, because the pictures were made on a computer without
Linux, Docker or WSL. CI compares them on a Windows runner.

## Goldens in euros

The Roboto font that comes with Flutter's tools has no hryvnia sign. Phones have
it. The golden tests replace the currency of the samples.

## Sync stores JSON records

The server has one table for all types and checks the content in functions.
Rejected: a table per type. Every schema change would need two migrations, and
the protocol only needs records and revisions.

## Refused operations get a new ID

A late copy of a refused message could otherwise use up the ID with old content,
and the correction would be lost.

## Testing SQL without Docker

`supabase/tests/run_without_docker.mjs` runs the same pgTAP tests on PGlite, a
Postgres inside Node. It replaces only the roles and the `auth` schema.
`supabase test db` remains the reference and runs in CI.

## Fonts

The app uses the system font with figures of equal width. Rejected: a bundled
font, which adds size and would have to cover Cyrillic and all currency signs.

## Session files

Local data, sample data and each account have separate database files. Only one
is open at a time.
