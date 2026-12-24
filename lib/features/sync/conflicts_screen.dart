import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/sync_controller.dart';
import '../../data/records.dart';
import '../../data/repositories/sync_repository.dart';
import '../../domain/budget.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/failure_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Versions that lost against another device, with the way to bring them back.
class ConflictsScreen extends ConsumerWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.conflicts)),
      body: AsyncView(
        value: ref.watch(conflictsProvider),
        builder: (conflicts) => conflicts.isEmpty
            ? EmptyState(
                icon: Icons.done_all,
                title: l10n.conflictsEmptyTitle,
                message: l10n.conflictsEmptyText,
              )
            : ContentWidth(
                child: ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(Space.m),
                      child: Text(l10n.conflictsText),
                    ),
                    for (final c in conflicts) _ConflictTile(c),
                  ],
                ),
              ),
      ),
    );
  }
}

class _ConflictTile extends ConsumerWidget {
  const _ConflictTile(this.conflict);

  final Conflict conflict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sync = ref.read(ledgerProvider).sync;
    Future<void> run(Future<Result<void>> action) async {
      final result = await action;
      if (result case Err(:final failure) when context.mounted) {
        showMessage(context, failureText(l10n, failure));
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Text(
              _describe(context, ref),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Text(
              '${conflict.byDeletion ? l10n.conflictDeleted : l10n.conflictReplaced} · '
              '${DateFormat.yMMMd(context.format.locale).add_Hm().format(conflict.at)}',
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: Tokens.of(context).muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: Wrap(
              children: [
                TextButton(
                  onPressed: () => run(sync.restore(conflict)),
                  child: Text(l10n.conflictRestore),
                ),
                TextButton(
                  onPressed: () => run(sync.dismiss(conflict)),
                  child: Text(l10n.conflictDismiss),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _describe(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final format = context.format;
    final accounts = ref.watch(accountNamesProvider).value ?? const {};
    final categories = ref.watch(categoriesProvider).value ?? const {};
    String entry(Transaction t, {bool withDate = true}) {
      final currency = accounts[t.accountId]?.currency;
      return [
        if (withDate) format.date(t.date),
        if (t.payee.isNotEmpty)
          t.payee
        else
          categories[t.splits.firstOrNull?.categoryId]?.name ??
              l10n.kindTransfer,
        if (currency != null)
          amountLabel(context, Money(t.minor, currency), signed: true),
        if (t.note.isNotEmpty) t.note,
      ].join(' · ');
    }

    return switch (conflict.value) {
      final Transaction t => entry(t),
      final RecurringRule r =>
        '${l10n.recurring}: ${entry(r.template, withDate: false)}',
      final Account a => '${l10n.account}: ${a.name}',
      final Category c => '${l10n.category}: ${c.name}',
      final Budget b =>
        '${l10n.budgetEdit}: '
            '${categories[b.categoryId]?.name ?? l10n.budgetOverall} · '
            '${amountLabel(context, Money(b.limits.lastOrNull?.minor ?? 0, Currency.of(b.currencyCode)))}',
      final ExchangeRate r => l10n.rateLine(
        r.from.code,
        '${r.rate}',
        r.to.code,
      ),
      final Setting s => '${l10n.settings}: ${s.value}',
      _ => '',
    };
  }
}
