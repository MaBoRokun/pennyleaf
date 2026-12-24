import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/preferences.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/currency.dart';
import '../../domain/money.dart';
import '../../domain/reports.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../accounts/accounts.dart';
import '../budgets/budgets.dart';
import '../recurring/recurring.dart';
import '../transactions/transactions.dart';

/// Income and spending of the current month. Sealed by [AsyncValue].
final monthFlowProvider = StreamProvider.autoDispose<Map<Currency, PeriodFlow>>(
  (ref) {
    final period = ref.watch(currentPeriodProvider);
    final base = ref.watch(ledgerSettingsProvider).value?.base;
    final rates = RateTable(ref.watch(ratesProvider).value ?? const []);
    return ref.watch(ledgerProvider).transactions.watchReportLines(period).map((
      lines,
    ) {
      if (base == null) return const {};
      final groups = linesByCurrency(lines, rates, base);
      return {
        if (groups.isEmpty) base: (period: period, income: 0, spending: 0),
        for (final MapEntry(key: currency, value: group) in groups.entries)
          currency: flowByPeriod(group, [period]).single,
      };
    });
  },
);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hidden = ref.watch(preferencesProvider.select((p) => p.hideAmounts));
    final wide = MediaQuery.sizeOf(context).width >= 900;
    const summary = [_SampleBanner(), _Total(), _Month(), _Waiting()];
    const lists = [_Accounts(), _Recent()];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navHome),
        actions: [
          IconButton(
            tooltip: hidden ? l10n.showAmounts : l10n.hideAmounts,
            icon: Icon(hidden ? Icons.visibility_off : Icons.visibility),
            onPressed: () => ref
                .read(preferencesProvider.notifier)
                .update((p) => p.copyWith(hideAmounts: !p.hideAmounts)),
          ),
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(accountsProvider),
        builder: (accounts) => accounts.isEmpty
            ? EmptyState(
                icon: Icons.account_balance_wallet_outlined,
                title: l10n.accountsEmptyTitle,
                message: l10n.accountsEmptyText,
                action: l10n.accountAdd,
                onAction: () => context.push(Routes.newAccount),
              )
            : wide
            ? ListView(
                padding: const EdgeInsets.only(bottom: Space.belowFab),
                children: const [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: summary,
                        ),
                      ),
                      Expanded(child: Column(children: lists)),
                    ],
                  ),
                ],
              )
            : ContentWidth(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: Space.belowFab),
                  children: const [...summary, ...lists],
                ),
              ),
      ),
    );
  }
}

class _SampleBanner extends ConsumerWidget {
  const _SampleBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(sessionProvider).value;
    if (session?.kind != SessionKind.sample) return const SizedBox.shrink();
    final demo = ref.watch(isDemoProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.s, Space.s),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, size: 20),
          const SizedBox(width: Space.s),
          Expanded(child: Text(demo ? l10n.demoBanner : l10n.sampleBanner)),
          if (!demo)
            TextButton(
              onPressed: () => ref
                  .read(sessionProvider.notifier)
                  .switchTo(SessionKind.local),
              child: Text(l10n.sampleLeave),
            ),
        ],
      ),
    );
  }
}

/// Everything the user owns, in the base currency if all rates are known.
class _Total extends ConsumerWidget {
  const _Total();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final accounts = ref.watch(accountsProvider).value ?? const [];
    final base = ref.watch(ledgerSettingsProvider).value?.base;
    if (base == null) return const SizedBox.shrink();
    final totals = totalsOf(
      accounts.map((a) => a.balance),
      RateTable(ref.watch(ratesProvider).value ?? const []),
      base,
      ref.watch(todayProvider),
    );
    final theme = Theme.of(context);
    final missingRate = totals.length > 1 || totals.keys.first != base;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.totalBalance,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: Tokens.of(context).muted,
                  ),
                ),
                for (final MapEntry(key: currency, value: minor)
                    in totals.entries)
                  AnimatedAmount(
                    Money(minor, currency),
                    style:
                        (missingRate
                                ? theme.textTheme.headlineMedium
                                : theme.textTheme.displaySmall)!
                            .copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.5,
                            ),
                  ),
              ],
            ),
          ),
          if (missingRate)
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => context.push(Routes.rates),
              icon: const Icon(Icons.currency_exchange, size: 18),
              label: Text(l10n.addRateForTotal(base.code)),
            ),
        ],
      ),
    );
  }
}

/// Whether this month is on track.
class _Month extends ConsumerWidget {
  const _Month();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final period = ref.watch(currentPeriodProvider);
    final flows = ref.watch(monthFlowProvider).value ?? const {};
    final budgets = ref.watch(budgetsProvider(period)).value ?? const [];
    final overall = budgets
        .where((b) => b.budget.categoryId == null && b.status != null)
        .firstOrNull;
    final theme = Theme.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.format.period(period),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: Space.m),
          if (overall != null) ...[
            BudgetMeter(view: overall, period: period),
            const SizedBox(height: Space.m),
          ],
          for (final MapEntry(key: currency, value: flow) in flows.entries)
            Wrap(
              spacing: Space.l,
              runSpacing: Space.s,
              children: [
                _Figure(
                  label: l10n.spending,
                  amount: Money(-flow.spending, currency),
                ),
                _Figure(
                  label: l10n.income,
                  amount: Money(flow.income, currency),
                  color: Tokens.of(context).income,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.amount, this.color});

  final String label;
  final Money amount;
  final Color? color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall!
              .copyWith(color: Tokens.of(context).muted),
        ),
        AmountText(amount, signed: true, color: color, shrink: true),
      ],
    ),
  );
}

/// Things that need the user: an unsaved entry and recurring entries that
/// wait for confirmation.
class _Waiting extends ConsumerWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final draft = ref.watch(draftProvider).value;
    final waiting =
        ref.watch(occurrencesProvider).value?.waiting ?? const <Never>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.s, 0),
            child: Row(
              children: [
                const Icon(Icons.edit_note),
                const SizedBox(width: Space.s),
                Expanded(child: Text(l10n.draftWaiting)),
                TextButton(
                  onPressed: () => context.push(
                    draft.isNew
                        ? Routes.newTransaction()
                        : Routes.transaction(draft.id),
                  ),
                  child: Text(l10n.continueAction),
                ),
              ],
            ),
          ),
        if (waiting.isNotEmpty) ...[
          SectionHeader(
            l10n.waitingTitle,
            action: waiting.length > 3 ? l10n.seeAll : null,
            onAction: () => context.go(Routes.plan),
          ),
          for (final o in waiting.take(3)) WaitingTile(o),
        ],
      ],
    );
  }
}

class _Accounts extends ConsumerWidget {
  const _Accounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          context.l10n.accounts,
          action: context.l10n.edit,
          onAction: () => context.push(Routes.accounts),
        ),
        for (final a in accounts)
          if (!a.account.archived) AccountTile(a),
      ],
    );
  }
}

class _Recent extends ConsumerWidget {
  const _Recent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final recent = ref.watch(
      transactionsProvider((filter: const TransactionFilter(), limit: 6)),
    );
    final items = recent.value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          l10n.recent,
          action: items.isEmpty ? null : l10n.seeAll,
          onAction: () => context.go(Routes.transactions),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.m),
            child: Text(l10n.transactionsEmptyText),
          ),
        for (final t in items) TransactionTile(t, showDate: true),
      ],
    );
  }
}
