import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/filter_query.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import '../../domain/reports.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/charts.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'report_model.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportSpan _span = ReportSpan.month;
  int _offset = 0;

  /// Stays on screen while the next period loads, so charts can morph.
  ReportData? _last;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = (span: _span, offset: _offset);
    final periods = reportPeriods(ref.watch(currentPeriodProvider), query);
    final range = (start: periods.first.start, end: periods.last.end);
    final report = ref.watch(reportProvider(query));
    _last = report.value ?? _last;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navReports)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: ChoiceBar(
              choices: {
                ReportSpan.month: l10n.spanMonth,
                ReportSpan.quarter: l10n.spanQuarter,
                ReportSpan.year: l10n.spanYear,
              },
              selected: _span,
              onSelected: (span) => setState(() {
                _span = span;
                _offset = 0;
              }),
            ),
          ),
          ContentWidth(
            child: PeriodSwitcher(
              label: context.format.period(range),
              onPrevious: () => setState(() => _offset--),
              onNext: _offset >= 0 ? null : () => setState(() => _offset++),
            ),
          ),
          Expanded(
            child: AsyncView(
              value: report.isLoading && _last != null
                  ? AsyncData(_last!)
                  : report,
              builder: (data) => data.isEmpty && data.balance.isEmpty
                  ? EmptyState(
                      icon: Icons.donut_large,
                      title: l10n.reportEmptyTitle,
                      message: l10n.reportEmptyText,
                      action: l10n.addTransaction,
                      onAction: () => context.push(Routes.newTransaction()),
                    )
                  : _Report(data),
            ),
          ),
        ],
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report(this.data);

  final ReportData data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final several = data.reports.length > 1;
    final categories = [
      for (final r in data.reports) ...[
        if (several) SectionHeader(r.currency.code),
        _Categories(report: r, range: data.range, kind: CategoryKind.expense),
        if (r.income.isNotEmpty)
          _Categories(report: r, range: data.range, kind: CategoryKind.income),
      ],
      if (data.isEmpty)
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Text(l10n.reportEmptyPeriod),
        ),
    ];
    final time = [
      for (final r in data.reports) _Flow(r),
      for (final MapEntry(key: currency, value: points) in data.balance.entries)
        _Balance(currency, points),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.belowFab),
      children: [
        if (several)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: TextButton.icon(
              onPressed: () => context.push(Routes.rates),
              icon: const Icon(Icons.currency_exchange, size: 18),
              label: Text(l10n.reportMissingRate),
            ),
          ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: categories)),
              Expanded(child: Column(children: time)),
            ],
          )
        else
          ContentWidth(child: Column(children: [...categories, ...time])),
      ],
    );
  }
}

/// Donut plus one labelled row per slice. The rows are the data table of the
/// chart: they carry every value in text.
class _Categories extends ConsumerWidget {
  const _Categories({
    required this.report,
    required this.range,
    required this.kind,
  });

  final CurrencyReport report;
  final DateRange range;
  final CategoryKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final format = context.format;
    final tokens = Tokens.of(context);
    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider).value ?? const {};
    final expense = kind == CategoryKind.expense;
    final slices = expense ? report.spending : report.income;
    final total = expense ? report.totalSpending : report.totalIncome;
    final previous = expense ? report.previousSpending : report.previousIncome;
    final title = expense ? l10n.spending : l10n.income;

    String name(CategorySlice s) => s.isOther
        ? l10n.otherCategories(s.categoryIds.length)
        : categories[s.categoryIds.single]?.name ?? '';
    Color color(CategorySlice s) => s.isOther
        ? tokens.muted
        : tokens.category(categories[s.categoryIds.single]?.color ?? 9);
    void open(CategorySlice s) => context.push(
      filteredTransactionsPath(
        TransactionFilter(
          kind: expense ? TransactionKind.expense : TransactionKind.income,
          range: range,
          categoryIds: {
            ...s.categoryIds,
            for (final c in categories.values)
              if (s.categoryIds.contains(c.parentId)) c.id,
          },
        ),
        title: name(s),
      ),
    );

    final positive = slices.where((s) => s.percent != null).toList();
    final change = percentChange(total, previous);
    final comparison = previous == 0 && total == 0
        ? null
        : change == null
        ? l10n.compareNothing
        : change == 0
        ? l10n.compareSame
        : change > 0
        ? l10n.compareMore(format.percent(change))
        : l10n.compareLess(format.percent(-change));
    return Column(
      children: [
        SectionHeader(title),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.xl,
            vertical: Space.s,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: DonutChart(
                summary: positive.isEmpty
                    ? l10n.donutEmpty(title)
                    : l10n.donutSummary(
                        title,
                        amountLabel(context, Money(total, report.currency)),
                        [
                          for (final s in positive)
                            '${name(s)} ${format.percent(s.percent!)}',
                        ].join(', '),
                      ),
                slices: [
                  for (final s in positive)
                    (label: name(s), value: s.minor, color: color(s)),
                ],
                onTap: (i) => open(positive[i]),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      child: AmountText(
                        Money(total, report.currency),
                        style: theme.textTheme.headlineSmall!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (comparison != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Text(
              comparison,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(color: tokens.muted),
            ),
          ),
        for (final s in slices)
          AmountRow(
            leading: s.isOther
                ? const IconBadge(icon: 'tag', color: 9)
                : IconBadge(
                    icon: categories[s.categoryIds.single]?.icon ?? 'tag',
                    color: categories[s.categoryIds.single]?.color ?? 9,
                  ),
            title: name(s),
            subtitle: s.minor == 0
                ? l10n.sliceEven
                : s.percent == null
                ? l10n.sliceRefunds
                : format.percent(s.percent!),
            trailing: AmountText(Money(s.minor, report.currency)),
            onTap: () => open(s),
          ),
      ],
    );
  }
}

class _Flow extends StatelessWidget {
  const _Flow(this.report);

  final CurrencyReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format = context.format;
    final tokens = Tokens.of(context);
    final currency = report.currency;
    final spendingColor = tokens.categories[1];
    final incomeColor = tokens.categories[5];
    String text(int minor) => amountLabel(context, Money(minor, currency));
    void open(int i) {
      final period = report.flows[i].period;
      context.push(
        filteredTransactionsPath(
          TransactionFilter(range: period),
          title: format.period(period),
        ),
      );
    }

    return Column(
      children: [
        SectionHeader(l10n.reportFlow),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Space.m,
                children: [
                  LegendItem(color: incomeColor, label: l10n.income),
                  LegendItem(color: spendingColor, label: l10n.spending),
                ],
              ),
              const SizedBox(height: Space.s),
              PairedBarChart(
                firstColor: incomeColor,
                secondColor: spendingColor,
                axisLabel: (minor) => AmountPrivacy.of(context)
                    ? '•••'
                    : format.compact(Money(minor, currency)),
                onTap: open,
                groups: [
                  for (final f in report.flows)
                    (
                      label: format.monthShort(f.period.start),
                      first: f.income,
                      second: f.spending,
                      semantics: l10n.flowSemantics(
                        format.period(f.period),
                        text(f.income),
                        text(f.spending),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        DataTableTile(
          headers: [l10n.period, l10n.income, l10n.spending],
          rows: [
            for (final f in report.flows)
              [format.period(f.period), text(f.income), text(f.spending)],
          ],
        ),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance(this.currency, this.points);

  final Currency currency;
  final List<BalancePoint> points;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format = context.format;
    String text(int minor) => amountLabel(context, Money(minor, currency));
    return Column(
      children: [
        SectionHeader('${l10n.reportBalance}, ${currency.code}'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: LineChart(
            color: Theme.of(context).colorScheme.primary,
            axisLabel: (minor) => AmountPrivacy.of(context)
                ? '•••'
                : format.compact(Money(minor, currency)),
            onTap: (i) => context.push(
              filteredTransactionsPath(
                TransactionFilter(
                  range: (
                    start: i == 0
                        ? points[i].date.addMonths(-1).addDays(1)
                        : points[i - 1].date.addDays(1),
                    end: points[i].date,
                  ),
                ),
                title: format.date(points[i].date),
              ),
            ),
            points: [
              for (final p in points)
                (
                  label: format.monthShort(p.date),
                  value: p.minor,
                  semantics: l10n.balanceSemantics(
                    format.date(p.date),
                    text(p.minor),
                  ),
                ),
            ],
          ),
        ),
        DataTableTile(
          headers: [l10n.date, l10n.reportBalance],
          rows: [
            for (final p in points) [format.date(p.date), text(p.minor)],
          ],
        ),
      ],
    );
  }
}

/// The values of a chart as text, folded away until asked for.
class DataTableTile extends StatelessWidget {
  const DataTableTile({required this.headers, required this.rows, super.key});

  final List<String> headers;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(String text, int column, {bool header = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        textAlign: column == 0 ? TextAlign.start : TextAlign.end,
        style:
            (header ? theme.textTheme.labelMedium : theme.textTheme.bodyMedium)!
                .copyWith(fontFeatures: tabularFigures),
      ),
    );
    return ExpansionTile(
      title: Text(context.l10n.showTable),
      shape: const Border(),
      childrenPadding: const EdgeInsets.symmetric(horizontal: Space.m),
      children: [
        Table(
          children: [
            TableRow(
              children: [
                for (final (i, h) in headers.indexed) cell(h, i, header: true),
              ],
            ),
            for (final row in rows)
              TableRow(
                children: [for (final (i, v) in row.indexed) cell(v, i)],
              ),
          ],
        ),
      ],
    );
  }
}
