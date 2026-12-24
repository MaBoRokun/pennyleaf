import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/filter_query.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/accounts_repository.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/amount_input.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../transactions/transactions.dart';

/// One account: balance, actions and latest entries.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({required this.id, super.key});

  final String id;

  Future<void> _adjust(
    BuildContext context,
    WidgetRef ref,
    AccountBalance value,
  ) async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _AdjustDialog(value),
    );
    if (target == null) return;
    final result = await ref
        .read(ledgerProvider)
        .accounts
        .adjustBalance(id, target);
    if (context.mounted) _report(context, result);
  }

  static void _report(BuildContext context, Result<void> result) {
    if (result case Err(:final failure)) {
      showMessage(context, failureText(context.l10n, failure));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Account account,
    List<AccountBalance> all,
  ) async {
    final l10n = context.l10n;
    final accounts = ref.read(ledgerProvider).accounts;
    final count = await accounts.transactionCount(id);
    if (!context.mounted) return;
    AccountDeletion? choice = const DeleteTransactions();
    if (count == 0) {
      final agreed = await confirm(
        context,
        title: l10n.accountDeleteTitle(account.name),
        message: l10n.accountDeleteEmpty,
        action: l10n.delete,
      );
      if (!agreed) return;
    } else {
      final others = [
        for (final a in all)
          if (a.account.id != id && a.account.currency == account.currency)
            a.account,
      ];
      choice = await showDialog<AccountDeletion>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.accountDeleteTitle(account.name)),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Text(l10n.accountDeleteText(count)),
            ),
            const SizedBox(height: Space.s),
            if (others.isNotEmpty)
              _Choice(
                title: l10n.accountDeleteMove,
                subtitle: l10n.accountDeleteMoveText,
                onTap: () async {
                  final to = await pickAccount(
                    context,
                    others,
                    title: l10n.accountDeleteMove,
                  );
                  if (to != null && context.mounted) {
                    Navigator.pop(context, MoveTransactions(to));
                  }
                },
              ),
            _Choice(
              title: l10n.accountDeleteAll,
              subtitle: l10n.accountDeleteAllText,
              destructive: true,
              onTap: () => Navigator.pop(context, const DeleteTransactions()),
            ),
            _Choice(title: l10n.cancel, onTap: () => Navigator.pop(context)),
          ],
        ),
      );
    }
    if (choice == null) return;
    final result = await accounts.delete(id, choice);
    if (!context.mounted) return;
    _report(context, result);
    if (result is Ok) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final all = ref.watch(accountsProvider).value ?? const [];
    final value = all.where((a) => a.account.id == id).firstOrNull;
    if (value == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.search_off,
          title: l10n.notFoundTitle,
          message: l10n.failureNotFound,
        ),
      );
    }
    final account = value.account;
    final filter = TransactionFilter(accountId: id);
    final entries =
        ref.watch(transactionsProvider((filter: filter, limit: 20))).value ??
        const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(account.name),
        actions: [
          IconButton(
            tooltip: l10n.edit,
            onPressed: () => context.push(Routes.editAccount(id)),
            icon: const Icon(Icons.edit_outlined),
          ),
          PopupMenuButton<VoidCallback>(
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => ref
                    .read(ledgerProvider)
                    .accounts
                    .setArchived(id, archived: !account.archived),
                child: Text(account.archived ? l10n.unarchive : l10n.archive),
              ),
              PopupMenuItem(
                value: () => _delete(context, ref, account, all),
                child: Text(l10n.delete),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: account.archived
          ? null
          : FloatingActionButton(
              tooltip: l10n.addTransaction,
              onPressed: () =>
                  context.push(Routes.newTransaction(accountId: id)),
              child: const Icon(Icons.add),
            ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Space.belowFab),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedAmount(
                    value.balance,
                    style: Theme.of(context).textTheme.displaySmall!
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: Space.s),
                  OutlinedButton.icon(
                    onPressed: () => _adjust(context, ref, value),
                    icon: const Icon(Icons.tune),
                    label: Text(l10n.adjustBalance),
                  ),
                ],
              ),
            ),
            SectionHeader(
              l10n.navTransactions,
              action: entries.isEmpty ? null : l10n.seeAll,
              onAction: () => context.push(
                filteredTransactionsPath(filter, title: account.name),
              ),
            ),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Space.m),
                child: Text(l10n.accountNoEntries),
              ),
            for (final t in entries)
              TransactionTile(t, accountId: id, showDate: true),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final String title;
  final String? subtitle;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: Space.l),
    title: Text(
      title,
      style: destructive
          ? TextStyle(color: Theme.of(context).colorScheme.error)
          : null,
    ),
    subtitle: subtitle == null ? null : Text(subtitle!),
    onTap: onTap,
  );
}

class _AdjustDialog extends StatefulWidget {
  const _AdjustDialog(this.value);

  final AccountBalance value;

  @override
  State<_AdjustDialog> createState() => _AdjustDialogState();
}

class _AdjustDialogState extends State<_AdjustDialog> {
  late final _text = TextEditingController(
    text: context.format.input(widget.value.balance),
  );
  bool _invalid = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final result = parseAmount(
      _text.text,
      widget.value.balance.currency,
      groupSeparator: context.format.groupSeparator,
    );
    if (result case AmountValue(:final minor)) {
      Navigator.pop(context, minor);
    } else {
      setState(() => _invalid = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.adjustBalance),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.adjustBalanceText),
            const SizedBox(height: Space.m),
            TextField(
              controller: _text,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.adjustBalanceField,
                suffixText: widget.value.balance.currency.code,
                errorText: _invalid ? l10n.amountInvalid : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
