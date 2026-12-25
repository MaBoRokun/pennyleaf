# Pennyleaf

A private personal finance tracker for Android and iOS, built with Flutter. It
shows where your money is, where it goes, and whether this month is on track.

Everything works without a network and without an account. The data is encrypted
on the device. Sync between your own devices is optional.

<p>
  <img src="docs/screenshots/overview.png" width="200" alt="Overview with total balance, this month's budget and accounts">
  <img src="docs/screenshots/editor.png" width="200" alt="Adding an expense with the calculator keypad and categories">
  <img src="docs/screenshots/reports.png" width="200" alt="Spending by category as a donut chart with a labelled list">
  <img src="docs/screenshots/plan-dark-uk.png" width="200" alt="Budgets in dark theme and Ukrainian">
</p>

## Features

- **Fast entry**: amount, category, save. The keypad calculates.
- **Accounts** in several currencies, transfers, balance corrections
- **Splits** across categories, refunds, tags, notes, undo
- **Budgets** with rollover, a month that starts on your payday, and "at this pace"
- **Recurring entries**, automatic or with confirmation
- **Reports** that you can tap to see the entries behind them
- **Search and filters**
- **Exchange rates that you enter.** A missing rate is never guessed.
- **CSV** import with preview and duplicate detection, CSV export
- **Backup** as one encrypted file
- **App lock**, hidden amounts, hidden in the app switcher
- **Reminders** for recurring entries and budgets
- English and Ukrainian, light and dark, phones and tablets

## Quick start

You need Flutter 3.50.2 or later. For Android you also need the Android SDK with
platform 37.

```sh
flutter pub get
flutter run
```

Choose **Explore with sample data** to see a year of entries. They are kept apart
from your own data.

## Commands

| Command | What it does |
|---|---|
| `dart run tool/verify.dart` | All checks: generated code, format, analysis, tests, coverage, builds |
| `dart run tool/verify.dart --no-builds` | The same without the Android and web builds |
| `flutter test` | Unit, widget and golden tests |
| `flutter test integration_test` | The main journeys on an emulator. **Removes an installed Pennyleaf and its data** |
| `flutter test test/golden --update-goldens` | New golden images, on Windows |
| `flutter run -d chrome -t lib/main_demo.dart` | The web demo |
| `dart run build_runner build` | Database code after a change |

## Architecture

```mermaid
flowchart LR
  UI[Screens] --> VM[Riverpod notifiers] --> R[Repositories] --> DB[(Encrypted SQLite)]
  DB -. streams .-> VM
  R --> D[Domain rules in pure Dart]
  DB <--> E[Sync engine] <--> S[(Supabase, optional)]
```

The local database is the single source of truth. More in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

| Document | Content |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | Layers, and one expense from tap to sync |
| [From Android to Flutter](docs/ANDROID_TO_FLUTTER.md) | For Kotlin and Compose developers |
| [Code tour](docs/CODE_TOUR.md) | A reading order with exercises |
| [Data model](docs/DATA_MODEL.md) | Tables, money, dates, migrations |
| [Sync](docs/SYNC.md) | Protocol, conflicts, limits |
| [Security](docs/SECURITY.md) | What is protected and what is not |
| [Edge cases](docs/EDGE_CASES.md) | Expected behavior and the test for each |
| [Performance](docs/PERFORMANCE.md) | Measurements with 50,000 entries |
| [Decisions](docs/DECISIONS.md) | What was chosen, and what was not |
| [Handoff](docs/HANDOFF.md) | What the owner still has to do |

## Testing

- Rules in `lib/domain` have full line coverage, partly through property tests
  with random input.
- Repository tests use a real in-memory SQLite database.
- Widget tests run the whole app with fake system services, and check contrast,
  touch targets and labels.
- A simulation lets three devices edit over a bad connection and compares them.
- The database rules on the server have their own tests in pgTAP.

## Known limits

- iOS is built and tested on a simulator only, never on an iPhone. See
  [Handoff](docs/HANDOFF.md).
- No bank connections and no automatic exchange rates, by design.
- Synced data is not end-to-end encrypted.
- The web version is a demo with sample data.
