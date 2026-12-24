import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/accounts_repository.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'account_edit_screen.dart';

class AccountTile extends StatelessWidget {
  const AccountTile(this.value, {super.key});

  final AccountBalance value;

  @override
  Widget build(BuildContext context) => AmountRow(
    leading: IconBadge(icon: value.account.icon, color: value.account.color),
    title: value.account.name,
    subtitle: accountTypeText(context.l10n, value.account.type),
    trailing: AmountText(value.balance),
    onTap: () => context.push(Routes.account(value.account.id)),
  );
}

/// Order and archive of accounts.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.accounts),
        actions: [
          IconButton(
            tooltip: l10n.accountAdd,
            onPressed: () => context.push(Routes.newAccount),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(accountsProvider),
        builder: (accounts) {
          final active = accounts.where((a) => !a.account.archived).toList();
          final archived = accounts.where((a) => a.account.archived).toList();
          if (accounts.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.accountsEmptyTitle,
              message: l10n.accountsEmptyText,
              action: l10n.accountAdd,
              onAction: () => context.push(Routes.newAccount),
            );
          }
          return ContentWidth(
            child: CustomScrollView(
              slivers: [
                SliverReorderableList(
                  itemCount: active.length,
                  onReorderItem: (from, to) {
                    final ids = [for (final a in active) a.account.id];
                    ids.insert(to, ids.removeAt(from));
                    ref.read(ledgerProvider).accounts.reorder([
                      ...ids,
                      for (final a in archived) a.account.id,
                    ]);
                  },
                  itemBuilder: (context, i) => Material(
                    key: ValueKey(active[i].account.id),
                    color: Colors.transparent,
                    child: Row(
                      children: [
                        Expanded(child: AccountTile(active[i])),
                        ReorderableDragStartListener(
                          index: i,
                          child: Semantics(
                            label: l10n.reorder,
                            child: const Padding(
                              padding: EdgeInsets.all(12),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (archived.isNotEmpty)
                  SliverList.list(
                    children: [
                      SectionHeader(l10n.archived),
                      for (final a in archived) AccountTile(a),
                    ],
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: Space.xl)),
              ],
            ),
          );
        },
      ),
    );
  }
}
