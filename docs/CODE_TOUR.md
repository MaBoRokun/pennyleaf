# Code tour

Fourteen stops, from the inside out. Each has one thing to notice and one small
exercise. Run `flutter test` after an exercise, and undo it with
`git checkout .`.

1. **[lib/domain/money.dart](../lib/domain/money.dart)** — Money is an integer.
   Notice that `allocate` gives left-over cents to the first parts, and that one
   function does all rounding.
   *Exercise:* change `divideHalfEven` to round halves up. Which tests notice?
2. **[lib/domain/recurrence.dart](../lib/domain/recurrence.dart)** — Occurrences
   are always computed from the start date. That is why the 31st comes back after
   February.
   *Exercise:* add "every weekday". Which `switch` statements does the compiler
   point to?
3. **[lib/domain/amount_input.dart](../lib/domain/amount_input.dart)** — A small
   parser with exact fractions, so `10÷3×3` is 10.
   *Exercise:* support a percent sign, `200+10%`.
4. **[test/domain/money_test.dart](../test/domain/money_test.dart)** and
   **[test/support/property.dart](../test/support/property.dart)** — Property
   tests check a rule with hundreds of random inputs and print the seed when one
   fails.
   *Exercise:* write a property for `rescaleSplits` with a single part.
5. **[lib/data/database.dart](../lib/data/database.dart)** — Tables, checks and
   indexes. The database refuses a transfer to the same account, even if the
   Dart code had a bug.
   *Exercise:* add a column and follow the steps in
   [DATA_MODEL.md](DATA_MODEL.md#migrations).
6. **[lib/data/records.dart](../lib/data/records.dart)** — The only place that
   writes user records. Notice how `put` adds the outbox entry.
   *Exercise:* find all callers of `write`. Why does the sync engine use it and
   not `put`?
7. **[lib/data/repositories/repository.dart](../lib/data/repositories/repository.dart)**
   — `write` for one unit of work, `watch` for streams.
   *Exercise:* throw an exception inside a `write` block and check that nothing
   was saved.
8. **[lib/app/providers.dart](../lib/app/providers.dart)** — How everything is
   wired. `sessionProvider` opens a database; the rest follows by itself.
   *Exercise:* trace what happens when `switchTo` is called.
9. **[lib/features/transactions/editor_controller.dart](../lib/features/transactions/editor_controller.dart)**
   — A view model with drafts, validation and protection against double taps.
   *Exercise:* remember the last used category for each payee.
10. **[lib/features/transactions/editor_screen.dart](../lib/features/transactions/editor_screen.dart)**
    — A screen without business rules. Notice `LayoutBuilder`: three layouts from
    the same parts.
    *Exercise:* move the keypad to the left in landscape.
11. **[lib/ui/charts.dart](../lib/ui/charts.dart)** — Three charts, touch and
    screen reader support without a package.
    *Exercise:* draw a line at the average of the bars.
12. **[test/widget/lock_test.dart](../test/widget/lock_test.dart)** — How to test
    the app life cycle without a device.
    *Exercise:* add a test for a delay of five minutes.
13. **[lib/data/sync/sync_engine.dart](../lib/data/sync/sync_engine.dart)** with
    [SYNC.md](SYNC.md) — Push, pull and conflicts.
    *Exercise:* delete the line `if (await _hasEntry(...)) return;` in `_receive`
    and run `flutter test test/sync`.
14. **[supabase/migrations](../supabase/migrations/20261224000000_sync.sql)** —
    The server trusts nothing. Notice that `sync_push` takes the user from the
    session.
    *Exercise:* allow a new record type and see which checks you need.
