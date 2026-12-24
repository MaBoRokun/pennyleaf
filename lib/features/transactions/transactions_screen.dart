import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/calendar_date.dart';
import '../../domain/entities.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'filter_sheet.dart';
import 'transaction_tile.dart';

/// All transactions, with search and filters. Without [title] it is the tab;
/// with one it is a drill-down from a chart, an account or a budget.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({
    this.initial = const TransactionFilter(),
    this.title,
    super.key,
  });

  final TransactionFilter initial;
  final String? title;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  static const _page = 100;

  late TransactionFilter _filter = widget.initial;
  late final _search = TextEditingController(text: widget.initial.text);
  Timer? _typing;
  int _limit = _page;

  /// Rows of the previous query. They stay until the next ones are ready, so
  /// loading a page does not lose the scroll position.
  List<Transaction>? _last;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _apply(TransactionFilter filter) => setState(() {
    _filter = filter;
    _limit = _page;
  });

  void _onSearch(String text) {
    _typing?.cancel();
    // Queries after a short pause instead of on every letter.
    _typing = Timer(
      const Duration(milliseconds: 200),
      () => _apply(_filter.withText(text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = ref.watch(
      transactionsProvider((filter: _filter, limit: _limit)),
    );
    _last = list.value ?? _last;
    final filters = _filter.withText('');
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.navTransactions)),
      body: ContentWidth(
        width: 760,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.s, Space.s),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: l10n.searchHint,
                        hintMaxLines: 3,
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: filters.isEmpty
                        ? l10n.filters
                        : l10n.filtersActive,
                    isSelected: !filters.isEmpty,
                    icon: const Icon(Icons.filter_list),
                    selectedIcon: const Badge(child: Icon(Icons.filter_list)),
                    onPressed: () async {
                      final next = await showFilterSheet(context, _filter);
                      if (next != null) _apply(next);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: AsyncView(
                value: list.isLoading && _last != null
                    ? AsyncData(_last!)
                    : list,
                builder: (items) => items.isEmpty
                    ? _empty(l10n)
                    : _TransactionList(
                        items: items,
                        accountId: _filter.accountId,
                        onEndReached: items.length < _limit
                            ? null
                            : () => setState(() => _limit += _page),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(AppLocalizations l10n) => _filter.isEmpty
      ? EmptyState(
          icon: Icons.receipt_long_outlined,
          title: l10n.transactionsEmptyTitle,
          message: l10n.transactionsEmptyText,
          action: l10n.addTransaction,
          onAction: () => context.push(Routes.newTransaction()),
        )
      : EmptyState(
          icon: Icons.search_off,
          title: l10n.searchEmptyTitle,
          message: l10n.searchEmptyText,
          action: l10n.filtersClear,
          onAction: () {
            _search.clear();
            _apply(const TransactionFilter());
          },
        );
}

class _TransactionList extends StatelessWidget {
  const _TransactionList({
    required this.items,
    required this.accountId,
    required this.onEndReached,
  });

  final List<Transaction> items;
  final String? accountId;
  final VoidCallback? onEndReached;

  @override
  Widget build(BuildContext context) => ListView.builder(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.only(bottom: Space.belowFab),
    itemCount: items.length,
    itemBuilder: (context, i) {
      if (i == items.length - 20 || i == items.length - 1) {
        final load = onEndReached;
        if (load != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => load());
        }
      }
      final t = items[i];
      final tile = TransactionTile(
        t,
        accountId: accountId,
        key: ValueKey(t.id),
      );
      if (i > 0 && items[i - 1].date == t.date) return tile;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_DayHeader(t.date), tile],
      );
    },
  );
}

class _DayHeader extends ConsumerWidget {
  const _DayHeader(this.date);

  final CalendarDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final text = date == today
        ? context.l10n.today
        : date == today.addDays(-1)
        ? context.l10n.yesterday
        : date.year == today.year
        ? context.format.weekday(date)
        : context.format.date(date);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge!
              .copyWith(color: Tokens.of(context).muted),
        ),
      ),
    );
  }
}
