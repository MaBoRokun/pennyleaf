import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// One transaction in a list. [accountId] is set in the list of one account:
/// a transfer then shows the side that belongs to that account.
class TransactionTile extends ConsumerWidget {
  const TransactionTile(
    this.transaction, {
    this.accountId,
    this.showDate = false,
    super.key,
  });

  final Transaction transaction;
  final String? accountId;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = transaction;
    final accounts = ref.watch(accountNamesProvider).value ?? const {};
    final categories = ref.watch(categoriesProvider).value ?? const {};
    String accountName(String? id) => switch (accounts[id]) {
      null => '',
      Account(deleted: true, :final name) => l10n.accountDeletedName(name),
      Account(:final name) => name,
    };
    final receiving = accountId != null && accountId == t.toAccountId;
    final account = accounts[receiving ? t.toAccountId : t.accountId];
    if (account == null) return const SizedBox(height: 60);
    final amount = Money(receiving ? t.toMinor! : t.minor, account.currency);

    final category = categories[t.splits.firstOrNull?.categoryId];
    final categoryName = t.splits.length > 1
        ? l10n.splitInto(t.splits.length)
        : category?.name ?? '';
    final (icon, color, kindName) = switch (t.kind) {
      TransactionKind.transfer => ('swap', 8, l10n.kindTransfer),
      TransactionKind.adjustment => ('adjust', 9, l10n.kindAdjustment),
      _ => (category?.icon ?? 'tag', category?.color ?? 9, categoryName),
    };
    final accountsText = t.kind == TransactionKind.transfer
        ? '${accountName(t.accountId)} → ${accountName(t.toAccountId)}'
        : accountName(t.accountId);
    final title = t.payee.isNotEmpty ? t.payee : kindName;
    final isRefund = t.kind == TransactionKind.expense && t.minor > 0;
    final subtitle = [
      if (showDate) context.format.dayAndMonth(t.date),
      if (isRefund) l10n.refund,
      if (t.payee.isNotEmpty) kindName,
      accountsText,
      if (t.note.isNotEmpty) t.note.replaceAll('\n', ' '),
    ].join(' · ');
    // A transfer in the general list neither earns nor spends money.
    final neutral = t.kind == TransactionKind.transfer && accountId == null;
    final tokens = Tokens.of(context);
    return AmountRow(
      leading: IconBadge(icon: icon, color: color),
      title: title,
      subtitle: subtitle,
      trailing: AmountText(
        neutral ? amount.abs() : amount,
        signed: !neutral,
        color: neutral
            ? tokens.muted
            : amount.isNegative
            ? tokens.spending
            : tokens.income,
      ),
      onTap: () => context.push(Routes.transaction(t.id)),
    );
  }
}
