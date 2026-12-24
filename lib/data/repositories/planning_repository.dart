import 'package:drift/drift.dart';

import '../../domain/budget.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../domain/recurrence.dart';
import '../../domain/reports.dart';
import '../records.dart';
import 'repository.dart';
import 'transactions_repository.dart';

/// A budget with its state in one period.
final class BudgetView {
  const BudgetView({
    required this.budget,
    required this.currency,
    required this.status,
    required this.unconverted,
  });

  final Budget budget;
  final Currency currency;

  /// Null before the budget's first period.
  final BudgetStatus? status;

  /// Spending that is not in [status], because no exchange rate is known.
  final Map<Currency, int> unconverted;
}

/// One occurrence that waits for a decision or lies ahead.
typedef Occurrence = ({RecurringRule rule, CalendarDate date});

/// Budgets, recurring rules and exchange rates.
final class PlanningRepository extends Repository {
  PlanningRepository(
    super.store, {
    required super.clock,
    required super.newId,
    required this.transactions,
  });

  final TransactionsRepository transactions;

  // Budgets

  Stream<List<BudgetView>> watchBudgets(DateRange period) => watch([
    db.budgets,
    db.budgetLimits,
    db.transactions,
    db.transactionSplits,
    db.categories,
    db.exchangeRates,
  ], () => budgetViews(period));

  Future<List<BudgetView>> budgetViews(DateRange period) async {
    final budgets = await store.budgets();
    if (budgets.isEmpty) return const [];
    var start = period.start;
    for (final b in budgets.where((b) => b.rollover)) {
      for (final limit in b.limits) {
        // A limit may start inside a period whose first day is earlier.
        final first = budgetPeriod(limit.from, period.start.day).start;
        if (first < start) start = first;
      }
    }
    final lines = await transactions.reportLines((
      start: start,
      end: period.end,
    ));
    final rates = RateTable(await this.rates());
    final parents = {
      for (final c in await db.select(db.categories).get()) c.id: c.parentId,
    };
    final views = [
      for (final b in budgets) _view(b, period, lines, rates, parents),
    ];
    // Overall first, then the budgets closest to their limit.
    return views..sort((a, b) {
      if (a.budget.categoryId == null) return -1;
      if (b.budget.categoryId == null) return 1;
      return a.budget.id.compareTo(b.budget.id);
    });
  }

  BudgetView _view(
    Budget budget,
    DateRange period,
    List<ReportLine> lines,
    RateTable rates,
    Map<String, String?> parents,
  ) {
    final currency = Currency.of(budget.currencyCode);
    final spent = <CalendarDate, int>{};
    final unconverted = <Currency, int>{};
    for (final line in lines) {
      if (line.kind != CategoryKind.expense) continue;
      final id = budget.categoryId;
      if (id != null &&
          line.categoryId != id &&
          parents[line.categoryId] != id) {
        continue;
      }
      final amount = rates.convert(line.amount, currency, line.date);
      if (amount != null) {
        final start = budgetPeriod(line.date, period.start.day).start;
        spent[start] = checkedAdd(spent[start] ?? 0, -amount.minor);
      } else if (period.contains(line.date)) {
        final original = line.amount;
        unconverted[original.currency] = checkedAdd(
          unconverted[original.currency] ?? 0,
          -original.minor,
        );
      }
    }
    return BudgetView(
      budget: budget,
      currency: currency,
      unconverted: unconverted,
      status: budgetStatus(
        budget,
        period: period,
        today: today,
        spentIn: (p) => spent[p.start] ?? 0,
      ),
    );
  }

  /// Creates a budget, or changes its limit from [period] onwards.
  Future<Result<void>> saveBudget({
    required String? id,
    required String? categoryId,
    required Currency currency,
    required bool rollover,
    required DateRange period,
    required int minor,
  }) => write(() async {
    if (minor < 0 || minor > maxAmountMinor) throw const Abort(TotalTooLarge());
    final budgets = await store.budgets();
    if (budgets.any((b) => b.categoryId == categoryId && b.id != id)) {
      throw const Abort(BudgetExists());
    }
    final existing = budgets.where((b) => b.id == id).firstOrNull;
    final base = Budget(
      id: existing?.id ?? newId(),
      categoryId: categoryId,
      currencyCode: existing?.currencyCode ?? currency.code,
      rollover: rollover,
      limits: existing?.limits ?? const [],
    );
    await store.put(
      Budget(
        id: base.id,
        categoryId: base.categoryId,
        currencyCode: base.currencyCode,
        rollover: base.rollover,
        limits: base.withLimit(period, minor),
      ),
    );
  });

  Future<Result<void>> deleteBudget(String id) => write(() async {
    final record =
        await store.get(RecordType.budget, id) ??
        (throw const Abort(NotFound()));
    await store.put(record.value, deleted: true);
  });

  // Recurring rules

  Future<List<RecurringRule>> rules() async {
    final rows = await (db.select(
      db.recurringRules,
    )..where((r) => r.deleted.not())).get();
    return [for (final r in rows) ruleFromRow(r)];
  }

  /// Rules whose accounts still exist. Another device may have deleted an
  /// account while this rule was created; such a rule rests until it is edited.
  Future<List<RecurringRule>> _workingRules() async {
    final accounts = await (db.select(
      db.accounts,
    )..where((a) => a.deleted.not())).get();
    final ids = {for (final a in accounts) a.id};
    return [
      for (final rule in await rules())
        if (ids.contains(rule.template.accountId) &&
            (rule.template.toAccountId == null ||
                ids.contains(rule.template.toAccountId)))
          rule,
    ];
  }

  Stream<List<RecurringRule>> watchRules() => watch([db.recurringRules], rules);

  /// Creates every missed occurrence of automatic rules once, in date order.
  ///
  /// IDs come from rule and date, so a second launch or device finds the entry
  /// already there. Deleted entries still count as created.
  Future<Result<int>> createDue() => write(() async {
    final due = <Occurrence>[
      for (final rule in await _workingRules())
        if (rule.automatic)
          for (final date in await _missing(rule, today))
            (rule: rule, date: date),
    ]..sort((a, b) => a.date.compareTo(b.date));
    final now = clock().millisecondsSinceEpoch;
    await transactions.saveAll([
      for (final o in due) o.rule.occurrence(o.date, createdAt: now),
    ], generated: true);
    return due.length;
  });

  Future<List<CalendarDate>> _missing(
    RecurringRule rule,
    CalendarDate through,
  ) async {
    final rows = await db
        .customSelect(
          'SELECT id FROM transactions WHERE rule_id = ?',
          variables: [Variable(rule.id)],
        )
        .get();
    final existing = {for (final r in rows) r.read<String>('id')};
    return [
      for (final date in rule.dueThrough(through))
        if (!existing.contains(occurrenceId(rule.id, date))) date,
    ];
  }

  /// Occurrences up to today that wait for confirmation, and the next one of
  /// every rule within [days].
  Stream<({List<Occurrence> waiting, List<Occurrence> upcoming})>
  watchOccurrences({int days = 31}) => watch([
    db.accounts,
    db.recurringRules,
    db.transactions,
  ], () => occurrences(days: days));

  Future<({List<Occurrence> waiting, List<Occurrence> upcoming})> occurrences({
    int days = 31,
  }) async {
    final waiting = <Occurrence>[];
    final upcoming = <Occurrence>[];
    for (final rule in await _workingRules()) {
      for (final date in await _missing(rule, today.addDays(days))) {
        if (date > today) {
          upcoming.add((rule: rule, date: date));
        } else if (!rule.automatic) {
          waiting.add((rule: rule, date: date));
        }
      }
    }
    int byDate(Occurrence a, Occurrence b) => a.date.compareTo(b.date);
    return (waiting: waiting..sort(byDate), upcoming: upcoming..sort(byDate));
  }

  Future<Result<void>> confirm(Occurrence o) => write(
    () => transactions.saveAll([
      o.rule.occurrence(o.date, createdAt: clock().millisecondsSinceEpoch),
    ]),
  );

  /// A skipped occurrence is stored as a deleted entry, so no launch and no
  /// other device creates it again.
  Future<Result<void>> skip(Occurrence o) => write(
    () => store.put(
      o.rule.occurrence(o.date, createdAt: clock().millisecondsSinceEpoch),
      deleted: true,
    ),
  );

  /// Saves a rule. Entries that already exist keep their values, and an edited
  /// rule never adds entries to the past.
  Future<Result<RecurringRule>> saveRule(RecurringRule rule) => write(() async {
    final sample = rule.occurrence(rule.schedule.start, createdAt: 0);
    if (validateTransaction(sample) case final problem?) {
      throw Abort(InvalidTransaction(problem));
    }
    final previous =
        (await store.get(RecordType.rule, rule.id))?.value as RecurringRule?;
    var activeFrom = rule.schedule.start;
    if (previous != null) {
      // Waiting occurrences stay; everything before them is settled.
      final waiting = previous.automatic
          ? const <CalendarDate>[]
          : await _missing(previous, today);
      activeFrom = waiting.firstOrNull ?? today.addDays(1);
      if (previous.activeFrom > activeFrom) {
        activeFrom = previous.activeFrom;
      }
    }
    final saved = RecurringRule(
      id: rule.id,
      schedule: rule.schedule,
      template: rule.template,
      automatic: rule.automatic,
      activeFrom: activeFrom,
    );
    await store.put(saved);
    return saved;
  });

  /// Deletes a rule. Past entries always stay; [deleteFuture] decides about
  /// entries that were already created with a date after today.
  Future<Result<void>> deleteRule(String id, {required bool deleteFuture}) =>
      write(() async {
        final record =
            await store.get(RecordType.rule, id) ??
            (throw const Abort(NotFound()));
        if (deleteFuture) {
          for (final t in await _futureEntries(id)) {
            await store.put(t, deleted: true);
          }
        }
        await store.put(record.value, deleted: true);
      });

  Future<int> futureEntryCount(String ruleId) async =>
      (await _futureEntries(ruleId)).length;

  Future<List<Transaction>> _futureEntries(String ruleId) async {
    final rows =
        await (db.select(db.transactions)..where(
              (t) =>
                  t.ruleId.equals(ruleId) &
                  t.deleted.not() &
                  t.date.isBiggerThanValue('$today'),
            ))
            .get();
    return store.assemble(rows);
  }

  // Exchange rates

  Future<List<ExchangeRate>> rates() async {
    final rows =
        await (db.select(db.exchangeRates)
              ..where((r) => r.deleted.not())
              ..orderBy([
                (r) => OrderingTerm.desc(r.date),
                (r) => OrderingTerm(expression: r.id),
              ]))
            .get();
    return [for (final r in rows) rateFromRow(r)];
  }

  Stream<List<ExchangeRate>> watchRates() => watch([db.exchangeRates], rates);

  Future<Result<void>> saveRate(ExchangeRate rate) =>
      write(() => store.put(rate));

  Future<Result<void>> deleteRate(ExchangeRate rate) =>
      write(() => store.put(rate, deleted: true));
}
