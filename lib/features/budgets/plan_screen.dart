import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/filter_query.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/planning_repository.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/budget.dart';
import '../../domain/calendar_date.dart';
import '../../domain/entities.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../recurring/recurring.dart';
import 'budget_meter.dart';

/// Budgets and recurring entries.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.navPlan),
        bottom: TabBar(
          tabs: [
            Tab(text: context.l10n.budgets),
            Tab(text: context.l10n.recurring),
          ],
        ),
      ),
      body: const TabBarView(children: [_Budgets(), RecurringList()]),
    ),
  );
}

class _Budgets extends ConsumerStatefulWidget {
  const _Budgets();

  @override
  ConsumerState<_Budgets> createState() => _BudgetsState();
}

class _BudgetsState extends ConsumerState<_Budgets> {
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final period = shiftPeriod(ref.watch(currentPeriodProvider), _offset);
    final categories = ref.watch(categoriesProvider).value ?? const {};
    return ContentWidth(
      child: Column(
        children: [
          PeriodSwitcher(
            label: context.format.period(period),
            onPrevious: () => setState(() => _offset--),
            onNext: _offset >= 0 ? null : () => setState(() => _offset++),
          ),
          Expanded(
            child: AsyncView(
              value: ref.watch(budgetsProvider(period)),
              builder: (views) {
                final shown = views.where((v) => v.status != null).toList();
                if (shown.isEmpty) {
                  return EmptyState(
                    icon: Icons.speed_outlined,
                    title: l10n.budgetsEmptyTitle,
                    message: _offset == 0
                        ? l10n.budgetsEmptyText
                        : l10n.budgetsEmptyPast,
                    action: _offset == 0 ? l10n.budgetAdd : null,
                    onAction: () => context.push(Routes.newBudget),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.only(bottom: Space.belowFab),
                  children: [
                    for (final v in shown) _tile(v, period, categories),
                    if (_offset == 0)
                      Padding(
                        padding: const EdgeInsets.all(Space.m),
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(Routes.newBudget),
                          icon: const Icon(Icons.add),
                          label: Text(l10n.budgetAdd),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BudgetView view,
    DateRange period,
    Map<String, Category> categories,
  ) {
    final l10n = context.l10n;
    final id = view.budget.categoryId;
    final name = id == null ? l10n.budgetOverall : categories[id]?.name ?? '';
    return InkWell(
      onTap: () => context.push(
        filteredTransactionsPath(
          TransactionFilter(
            kind: TransactionKind.expense,
            range: period,
            categoryIds: id == null
                ? const {}
                : {
                    id,
                    for (final c in categories.values)
                      if (c.parentId == id) c.id,
                  },
          ),
          title: name,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.xs, Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (id != null) ...[
                  IconBadge(
                    icon: categories[id]?.icon ?? 'tag',
                    color: categories[id]?.color ?? 9,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.budgetEditNamed(name),
                  onPressed: () => context.push(Routes.budget(view.budget.id)),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: BudgetMeter(view: view, period: period),
            ),
          ],
        ),
      ),
    );
  }
}
