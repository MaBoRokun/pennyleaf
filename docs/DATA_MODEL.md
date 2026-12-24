# Data model

The tables are defined in `lib/data/database.dart`. Every user record has a text
ID made on the device and a `deleted` flag. Deleting only sets the flag, because
other devices have to hear about it and undo has to work.

```mermaid
erDiagram
  accounts ||--o{ transactions : "account_id"
  accounts ||--o{ transactions : "to_account_id (transfers)"
  transactions ||--o{ transaction_splits : ""
  transactions ||--o{ transaction_tags : ""
  categories ||--o{ transaction_splits : ""
  categories ||--o{ categories : "parent_id"
  categories ||--o| budgets : "category_id"
  budgets ||--o{ budget_limits : ""
  recurring_rules ||--o{ transactions : "rule_id"
  accounts {
    text id PK
    text currency
    int opening_minor
  }
  transactions {
    text id PK
    text kind "expense, income, transfer, adjustment"
    text date "YYYY-MM-DD"
    int minor "signed effect on the account"
    int to_minor "transfers only"
    text search_text "lower case"
  }
  transaction_splits {
    text category_id FK
    int minor
  }
  budget_limits {
    text from_date
    int minor
  }
  recurring_rules {
    text template "JSON"
    text active_from
  }
  exchange_rates {
    text id "FROM_TO_DATE"
    int value
    int scale
  }
```

`settings` holds the base currency and the first day of the month. `drafts` holds
unsaved form input. `outbox`, `sync_revisions`, `sync_deferred`, `conflicts` and
`sync_values` belong to sync and stay empty without an account.

## Money

- An amount is an integer number of minor units plus a currency. No `double` is
  used for money anywhere; charts convert to pixels at the last moment.
- `lib/domain/currency.dart` knows the real number of decimals: 0 for JPY, 2 for
  UAH, 3 for KWD.
- One amount is limited to 999,999,999,999 minor units. Sums are checked against
  2^53 - 1, the largest integer that is exact in a browser. A save that would
  exceed it is refused.
- `minor` is the signed effect on the account. Spending is negative. A refund is
  an expense with a positive amount, so it lowers spending instead of raising
  income.
- The splits of an entry have the same sign as the entry and add up to it.
- A transfer is one row with both accounts and both amounts. Its two sides
  cannot be separated.
- Balances are never stored. They are the opening balance plus the history.
- Rates are integers with a scale: 41.25 is 4125 with scale 2. One function,
  `divideHalfEven` in `lib/domain/money.dart`, does all rounding.

## Dates

A date is a calendar date without time or zone, stored as text. Travelling does
not move an entry to another day. `created_at` only orders entries within a day.

An entry with a future date counts towards the balance as soon as it exists.

## Rates and missing rates

A rate applies from its date until a newer one. If any amount in a total has no
rate on its day, the app shows one total per currency. It never guesses.

## Budgets

`budget_limits` keeps the history of limits. Changing a limit applies from the
current period on, so earlier months still show what they were measured against.

## Recurring entries

The ID of a created entry is `<rule>_<date>`. Creating it twice, on two launches
or two devices, gives the same row. Skipping an occurrence stores a deleted row
with that ID, so it is not created again. `active_from` marks where an edited
rule starts to count.

## CSV and backup

A CSV export contains entries only: no opening balances, budgets, rules or rates.
A backup contains everything.

## Indexes

| Index | Used by |
|---|---|
| `transactions_by_date` | entry list, reports |
| `transactions_by_account`, `transactions_by_receiver` | balances |
| `transactions_rule` | recurring entries |
| `splits_category`, `tags_tag` | category and tag filters |

`test/data/transactions_test.dart` checks the query plans. Text search has to
read the entries, because it looks for text in the middle of words; it reads
them in date order.

## Migrations

The schema version is 2. Version 2 added the sync tables. The exported schemas
are in `drift_schemas/`, and `test/data/migration_test.dart` upgrades each old
version, compares the result with a new database, and checks that data survives.

To change the schema:

```sh
# edit lib/data/database.dart and raise schemaVersion, then
dart run drift_dev schema dump lib/data/database.dart drift_schemas/
dart run drift_dev schema steps drift_schemas/ lib/data/schema_versions.g.dart
dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/generated_migrations/
dart run build_runner build
```

Then add the new step to `migration` in `lib/data/database.dart`.
