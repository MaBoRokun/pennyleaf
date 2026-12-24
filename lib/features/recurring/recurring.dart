import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/planning_repository.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../domain/recurrence.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/failure_text.dart';
import '../../ui/recurrence_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

final rulesProvider = StreamProvider.autoDispose<List<RecurringRule>>(
  (ref) => ref.watch(ledgerProvider).planning.watchRules(),
);

/// Name, category and amount of a rule's transaction.
({String title, String icon, int color, Money? amount}) _describe(
  AppLocalizations l10n,
  WidgetRef ref,
  RecurringRule rule,
) {
  final t = rule.template;
  final account = ref.watch(accountNamesProvider).value?[t.accountId];
  final category = ref
      .watch(categoriesProvider)
      .value?[t.splits.firstOrNull?.categoryId];
  return (
    title: t.payee.isNotEmpty
        ? t.payee
        : t.kind == TransactionKind.transfer
        ? l10n.kindTransfer
        : category?.name ?? '',
    icon: t.kind == TransactionKind.transfer ? 'swap' : category?.icon ?? 'tag',
    color: category?.color ?? 8,
    amount: account == null ? null : Money(t.minor, account.currency),
  );
}

/// An occurrence that waits for confirmation, with its two answers.
class WaitingTile extends ConsumerWidget {
  const WaitingTile(this.occurrence, {super.key});

  final Occurrence occurrence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = _describe(l10n, ref, occurrence.rule);
    final planning = ref.read(ledgerProvider).planning;
    Future<void> run(Future<Result<void>> action) async {
      final result = await action;
      if (result case Err(:final failure) when context.mounted) {
        showMessage(context, failureText(l10n, failure));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmountRow(
          leading: IconBadge(icon: d.icon, color: d.color),
          title: d.title,
          subtitle: context.format.date(occurrence.date),
          trailing: d.amount == null
              ? const SizedBox.shrink()
              : AmountText(d.amount!, signed: true),
          onTap: () => context.push(
            Routes.newTransaction(
              occurrence: occurrenceId(occurrence.rule.id, occurrence.date),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 60, end: Space.m),
          child: Wrap(
            spacing: Space.s,
            children: [
              FilledButton.tonal(
                onPressed: () => run(planning.confirm(occurrence)),
                child: Text(l10n.occurrenceConfirm),
              ),
              TextButton(
                onPressed: () => run(planning.skip(occurrence)),
                child: Text(l10n.occurrenceSkip),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class RecurringList extends ConsumerWidget {
  const RecurringList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final occurrences = ref.watch(occurrencesProvider).value;
    final waiting = occurrences?.waiting ?? const [];
    final upcoming = occurrences?.upcoming ?? const [];
    return AsyncView(
      value: ref.watch(rulesProvider),
      builder: (rules) => rules.isEmpty
          ? EmptyState(
              icon: Icons.autorenew,
              title: l10n.rulesEmptyTitle,
              message: l10n.rulesEmptyText,
              action: l10n.ruleAdd,
              onAction: () => context.push(Routes.newRule),
            )
          : ContentWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: Space.belowFab),
                children: [
                  if (waiting.isNotEmpty) SectionHeader(l10n.waitingTitle),
                  for (final o in waiting) WaitingTile(o),
                  if (upcoming.isNotEmpty) SectionHeader(l10n.upcomingTitle),
                  for (final o in upcoming.take(8)) _UpcomingTile(o),
                  SectionHeader(
                    l10n.rulesTitle,
                    action: l10n.add,
                    onAction: () => context.push(Routes.newRule),
                  ),
                  for (final rule in rules) _RuleTile(rule),
                ],
              ),
            ),
    );
  }
}

class _UpcomingTile extends ConsumerWidget {
  const _UpcomingTile(this.occurrence);

  final Occurrence occurrence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = _describe(context.l10n, ref, occurrence.rule);
    return AmountRow(
      leading: IconBadge(icon: d.icon, color: d.color),
      title: d.title,
      subtitle: context.format.weekday(occurrence.date),
      trailing: d.amount == null
          ? const SizedBox.shrink()
          : AmountText(
              d.amount!,
              signed: true,
              color: Tokens.of(context).muted,
            ),
      onTap: () => _chooseScope(context),
    );
  }

  /// One occurrence or the whole rule.
  Future<void> _chooseScope(BuildContext context) async {
    final l10n = context.l10n;
    final rule = occurrence.rule;
    final path = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(l10n.editOccurrence),
              subtitle: Text(context.format.date(occurrence.date)),
              onTap: () => Navigator.pop(
                context,
                Routes.newTransaction(
                  occurrence: occurrenceId(rule.id, occurrence.date),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.autorenew),
              title: Text(l10n.editRule),
              subtitle: Text(l10n.editRuleHint),
              onTap: () => Navigator.pop(context, Routes.rule(rule.id)),
            ),
          ],
        ),
      ),
    );
    if (path != null && context.mounted) await context.push(path);
  }
}

class _RuleTile extends ConsumerWidget {
  const _RuleTile(this.rule);

  final RecurringRule rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = _describe(l10n, ref, rule);
    return Row(
      children: [
        Expanded(
          child: AmountRow(
            leading: IconBadge(icon: d.icon, color: d.color),
            title: d.title,
            subtitle:
                '${scheduleText(l10n, rule.schedule)} · '
                '${rule.automatic ? l10n.ruleModeAutomatic : l10n.ruleModeAsk}',
            trailing: d.amount == null
                ? const SizedBox.shrink()
                : AmountText(d.amount!, signed: true),
            onTap: () => context.push(Routes.rule(rule.id)),
          ),
        ),
        IconButton(
          tooltip: l10n.ruleDeleteNamed(d.title),
          onPressed: () => _delete(context, ref),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final planning = ref.read(ledgerProvider).planning;
    final future = await planning.futureEntryCount(rule.id);
    if (!context.mounted) return;
    final deleteFuture = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(l10n.ruleDeleteTitle),
        content: Text(
          future == 0 ? l10n.ruleDeleteText : l10n.ruleDeleteFuture(future),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          if (future > 0)
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.ruleDeleteKeep),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(future == 0 ? l10n.delete : l10n.ruleDeleteWithFuture),
          ),
        ],
      ),
    );
    if (deleteFuture == null) return;
    final result = await planning.deleteRule(
      rule.id,
      deleteFuture: deleteFuture,
    );
    if (context.mounted) succeeded(context, result);
  }
}
