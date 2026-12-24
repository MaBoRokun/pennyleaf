import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/budget.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart' as domain;
import '../../domain/money.dart';
import '../../domain/reports.dart';

/// Length of a report in budget months.
enum ReportSpan {
  month(1),
  quarter(3),
  year(12);

  const ReportSpan(this.months);
  final int months;
}

typedef ReportQuery = ({ReportSpan span, int offset});

/// The reported months, oldest first. A quarter or a year ends with the
/// current month, shifted by [offset] spans.
List<DateRange> reportPeriods(DateRange current, ReportQuery query) {
  final months = query.span.months;
  return [
    for (var i = months - 1; i >= 0; i--)
      shiftPeriod(current, query.offset * months - i),
  ];
}

/// Everything the report screen shows in one currency.
@immutable
final class CurrencyReport {
  const CurrencyReport({
    required this.currency,
    required this.spending,
    required this.income,
    required this.flows,
    required this.previousSpending,
    required this.previousIncome,
  });

  final Currency currency;
  final List<CategorySlice> spending;
  final List<CategorySlice> income;

  /// Six months for a single month, so that the bars can be compared.
  final List<PeriodFlow> flows;
  final int previousSpending;
  final int previousIncome;

  int get totalSpending => checkedSum(spending.map((s) => s.minor));
  int get totalIncome => checkedSum(income.map((s) => s.minor));
}

@immutable
final class ReportData {
  const ReportData({
    required this.range,
    required this.reports,
    required this.balance,
  });

  final DateRange range;

  /// One in the base currency, or one per currency when a rate is missing.
  final List<CurrencyReport> reports;
  final Map<Currency, List<BalancePoint>> balance;

  bool get isEmpty =>
      reports.every((r) => r.spending.isEmpty && r.income.isEmpty);
}

final reportProvider = StreamProvider.autoDispose
    .family<ReportData, ReportQuery>((ref, query) {
      final ledger = ref.watch(ledgerProvider);
      final background = ref.watch(backgroundProvider);
      final base = ref.watch(ledgerSettingsProvider).value!.base;
      final current = ref.watch(currentPeriodProvider);
      final rates = ref.watch(ratesProvider).value ?? const [];
      final parents = {
        for (final c
            in (ref.watch(categoriesProvider).value ?? const {}).values)
          c.id: c.parentId ?? c.id,
      };
      final periods = reportPeriods(current, query);
      final bars = periods.length > 1
          ? periods
          : [for (var i = 5; i >= 0; i--) shiftPeriod(periods.single, -i)];
      final range = (start: periods.first.start, end: periods.last.end);
      final previous = (
        start: shiftPeriod(periods.first, -periods.length).start,
        end: range.start.addDays(-1),
      );
      final loaded = (
        start: previous.start < bars.first.start
            ? previous.start
            : bars.first.start,
        end: range.end,
      );
      return ledger.transactions.watchReportLines(loaded).asyncMap((
        lines,
      ) async {
        final accounts = await ledger.accounts.all();
        final changes = [
          for (final a in accounts)
            (
              opening: Money(a.account.openingMinor, a.account.currency),
              changes: await ledger.accounts.changes(a.account.id),
            ),
        ];
        return background(_buildReport, (
          lines: lines,
          rates: rates,
          base: base,
          parents: parents,
          range: range,
          previous: previous,
          bars: bars,
          accounts: changes,
        ));
      });
    });

typedef _Input = ({
  List<ReportLine> lines,
  List<domain.ExchangeRate> rates,
  Currency base,
  Map<String, String> parents,
  DateRange range,
  DateRange previous,
  List<DateRange> bars,
  List<({Money opening, List<BalanceChange> changes})> accounts,
});

/// Runs in another isolate, so a year of entries does not drop frames.
ReportData _buildReport(_Input input) {
  final rates = RateTable(input.rates);
  final groups = linesByCurrency(input.lines, rates, input.base);
  int total(Iterable<ReportLine> lines, domain.CategoryKind kind) {
    final sign = kind == domain.CategoryKind.expense ? -1 : 1;
    return checkedSum([
      for (final l in lines)
        if (l.kind == kind) sign * l.amount.minor,
    ]);
  }

  return ReportData(
    range: input.range,
    reports: [
      for (final MapEntry(key: currency, value: lines) in groups.entries)
        () {
          final now = lines.where((l) => input.range.contains(l.date)).toList();
          final before = lines
              .where((l) => input.previous.contains(l.date))
              .toList();
          List<CategorySlice> slices(domain.CategoryKind kind) =>
              categoryBreakdown(
                now,
                kind: kind,
                rollUp: (id) => input.parents[id] ?? id,
              );
          return CurrencyReport(
            currency: currency,
            spending: slices(domain.CategoryKind.expense),
            income: slices(domain.CategoryKind.income),
            flows: flowByPeriod(lines, input.bars),
            previousSpending: total(before, domain.CategoryKind.expense),
            previousIncome: total(before, domain.CategoryKind.income),
          );
        }(),
    ],
    balance: balanceHistory(
      input.accounts,
      dates: [for (final p in input.bars) p.end],
      rates: rates,
      base: input.base,
    ),
  );
}
