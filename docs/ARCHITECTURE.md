# Architecture

The app follows the official Flutter architecture guide: views, view models,
repositories and services, grouped by feature. The local database is the single
source of truth. Screens watch it, and everything else only changes it.

```mermaid
flowchart TD
  subgraph features["lib/features (screens and their notifiers)"]
    V[Widget] --> N[Notifier or stream provider]
  end
  subgraph app["lib/app (wiring)"]
    P[providers.dart] --- R[router.dart]
    S[sync_controller.dart] --- M[reminder_service.dart]
  end
  subgraph data["lib/data"]
    Repo[repositories] --> Store[records.dart: RecordStore]
    Store --> DB[(Drift database, encrypted)]
    Engine[sync/sync_engine.dart] --> Store
    Files[csv, backup] --> Store
  end
  subgraph domain["lib/domain (pure Dart)"]
    D[money, dates, recurrence, budgets, reports]
  end
  N --> P --> Repo
  Repo --> D
  DB -. "table changed" .-> Repo -. stream .-> N
  Engine <--> Server[(Supabase, optional)]
```

## Layers and their rules

| Folder | Contains | May import |
|---|---|---|
| `lib/domain` | Entities and rules without I/O | Dart core libraries only |
| `lib/data` | Database, repositories, files, sync, platform services | `domain` |
| `lib/ui` | Theme, shared widgets, charts, formatting | `domain`, `l10n` |
| `lib/features` | One folder per feature | `app`, `data`, `domain`, `ui`, and the public file of another feature |
| `lib/app` | Start-up, navigation, provider wiring | everything |

`test/architecture_test.dart` scans all imports and fails when a rule is broken.
In particular, features never import `drift` or `supabase_flutter`, and a
feature uses another one only through its public file, such as
`lib/features/budgets/budgets.dart`.

## Ideas that shape the code

- **One write path.** Every user record is written by `RecordStore` in
  `lib/data/records.dart`. Repositories, CSV import, restore and sync all use
  it, so the rule "a change and its outbox entry share one transaction" lives in
  one place.
- **One transaction per action.** `Repository.write` in
  `lib/data/repositories/repository.dart` opens a transaction, runs the work and
  turns any error into a typed `AppFailure`. Nothing is half saved.
- **Reads are streams.** `Repository.watch` runs a query again whenever one of
  its tables changes.
- **State is sealed.** Most view models expose Riverpod's `AsyncValue`, which is
  a sealed class with loading, error and data. Flows with more steps have their
  own, such as `ImportState` and `SyncStatus`.
- **Time, IDs and randomness are injected** through `clockProvider`,
  `idGeneratorProvider` and `randomProvider`, so tests are repeatable.
- **Seams only where needed.** Interfaces exist for the operating system
  (`lib/data/platform/platform.dart`), the database files
  (`lib/data/database_opener.dart`) and the server
  (`lib/data/sync/sync_server.dart`). Each has a second implementation in the
  web demo or in the tests. Repositories have no interface: tests use the real
  ones over an in-memory SQLite database.

## The path of one new expense

1. **Tap.** `EditorScreen` in `lib/features/transactions/editor_screen.dart`
   shows the keypad. Each key goes to `EditorController.pressKey`, which calls
   the pure function `pressAmountKey` in `lib/domain/amount_input.dart`. The
   form state is also saved as a draft, so it survives a killed process.
2. **Save.** `EditorController.save` marks the state as saving, which makes a
   second tap harmless, and builds a `Transaction`.
3. **Rules.** `TransactionsRepository.save` opens a database transaction,
   checks the entry with `validateTransaction` in `lib/domain/entities.dart`
   and checks that the balances stay exact.
4. **Database.** `RecordStore.put` writes the entry, its splits and its tags.
   If the database belongs to an account, it adds an outbox entry as well. Then
   the transaction commits.
5. **Balance.** Drift reports that `transactions` changed.
   `AccountsRepository.watchAll` sums the history again, and the amount on the
   overview counts to its new value.
6. **Budget.** `PlanningRepository.watchBudgets` runs again. `budgetStatus` in
   `lib/domain/budget.dart` returns what is left and the projection. If a limit
   of 80% or 100% was crossed, `lib/app/reminder_service.dart` shows a
   notification.
7. **Chart.** If the reports are open, `reportProvider` loads the lines of the
   period and computes the slices in another isolate. The donut moves from the
   old shares to the new ones.
8. **Sync.** `SyncController` sees a waiting outbox entry and runs the engine
   three seconds later. The screen never waited for it. `docs/SYNC.md`
   continues from here.

## Start-up

`lib/main.dart` creates the platform services and starts `PennyleafApp`. Two
gates in `lib/app/app.dart` stand between the router and the screen:

1. `LockGate` covers everything while the app is locked. It sits above the
   navigator, so a link opened while locked appears after unlocking.
2. `_DataGate` shows the recovery screen if the database cannot be opened, the
   welcome screen if it is empty, and otherwise the app.

`lib/main_demo.dart` starts the same app with browser storage, sample data and
without lock, reminders and sync.
