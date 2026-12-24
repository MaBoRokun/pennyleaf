import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/repositories/transactions_repository.dart';
import '../../domain/amount_input.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

extension FilterCopy on TransactionFilter {
  TransactionFilter withText(String text) => TransactionFilter(
    text: text,
    kind: kind,
    accountId: accountId,
    categoryIds: categoryIds,
    tag: tag,
    range: range,
    minMinor: minMinor,
    maxMinor: maxMinor,
  );
}

/// Returns the new filter, or null when the sheet was dismissed.
Future<TransactionFilter?> showFilterSheet(
  BuildContext context,
  TransactionFilter current,
) => showModalBottomSheet<TransactionFilter>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _FilterSheet(current),
);

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet(this.initial);

  final TransactionFilter initial;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late TransactionKind? _kind = widget.initial.kind;
  late String? _account = widget.initial.accountId;
  late Set<String> _categories = widget.initial.categoryIds;
  late String? _tag = widget.initial.tag;
  late DateRange? _range = widget.initial.range;
  late final _min = TextEditingController(text: _text(widget.initial.minMinor));
  late final _max = TextEditingController(text: _text(widget.initial.maxMinor));

  /// Amounts have no currency of their own here, so they are read with the
  /// decimals of the chosen account or of the base currency.
  Currency get _currency =>
      ref.read(accountNamesProvider).value?[_account]?.currency ??
      ref.read(ledgerSettingsProvider).value!.base;

  String _text(int? minor) =>
      minor == null ? '' : context.format.input(Money(minor, _currency));

  int? _minor(TextEditingController controller) => switch (parseAmount(
    controller.text,
    _currency,
    groupSeparator: context.format.groupSeparator,
  )) {
    AmountValue(:final minor) => minor.abs(),
    AmountInvalid() => null,
  };

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _apply() => Navigator.pop(
    context,
    TransactionFilter(
      text: widget.initial.text,
      kind: _kind,
      accountId: _account,
      categoryIds: _categories,
      tag: _tag,
      range: _range,
      minMinor: _minor(_min),
      maxMinor: _minor(_max),
    ),
  );

  Widget _amount(TextEditingController controller, String label) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = ref.watch(accountsProvider).value ?? const [];
    final categories = ref.watch(categoriesProvider).value ?? const {};
    final tags = ref.watch(tagsProvider).value ?? const [];
    final names = [for (final id in _categories) ?categories[id]?.name];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.m,
          0,
          Space.m,
          Space.m + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.filters,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              children: [
                for (final (kind, label) in [
                  (TransactionKind.expense, l10n.kindExpense),
                  (TransactionKind.income, l10n.kindIncome),
                  (TransactionKind.transfer, l10n.kindTransfer),
                  (TransactionKind.adjustment, l10n.kindAdjustment),
                ])
                  FilterChip(
                    label: Text(label),
                    selected: _kind == kind,
                    onSelected: (on) =>
                        setState(() => _kind = on ? kind : null),
                  ),
              ],
            ),
            const SizedBox(height: Space.m),
            _Clearable(
              onClear: _range == null
                  ? null
                  : () => setState(() => _range = null),
              child: PickerField(
                label: l10n.dateRange,
                value: _range == null
                    ? l10n.any
                    : '${context.format.date(_range!.start)} – '
                          '${context.format.date(_range!.end)}',
                onTap: () async {
                  final range = await pickRange(context, _range);
                  if (range != null) setState(() => _range = range);
                },
              ),
            ),
            const SizedBox(height: Space.s),
            _Clearable(
              onClear: _account == null
                  ? null
                  : () => setState(() => _account = null),
              child: PickerField(
                label: l10n.account,
                value:
                    accounts
                        .where((a) => a.account.id == _account)
                        .firstOrNull
                        ?.account
                        .name ??
                    l10n.any,
                onTap: () async {
                  final id = await pickAccount(
                    context,
                    accounts.map((a) => a.account),
                    title: l10n.account,
                  );
                  if (id != null) setState(() => _account = id);
                },
              ),
            ),
            const SizedBox(height: Space.s),
            _Clearable(
              onClear: _categories.isEmpty
                  ? null
                  : () => setState(() => _categories = {}),
              child: PickerField(
                label: l10n.category,
                value: names.isEmpty ? l10n.any : names.join(', '),
                onTap: () async {
                  final id = await pickCategory(
                    context,
                    categories.values,
                    _kind == TransactionKind.income
                        ? CategoryKind.income
                        : CategoryKind.expense,
                  );
                  if (id == null) return;
                  setState(
                    () => _categories = {
                      id,
                      // A main category includes its subcategories.
                      for (final c in categories.values)
                        if (c.parentId == id) c.id,
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: Space.s),
            if (hasLargeText(context)) ...[
              _amount(_min, l10n.amountFrom),
              const SizedBox(height: Space.s),
              _amount(_max, l10n.amountTo),
            ] else
              Row(
                children: [
                  Expanded(child: _amount(_min, l10n.amountFrom)),
                  const SizedBox(width: Space.s),
                  Expanded(child: _amount(_max, l10n.amountTo)),
                ],
              ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              Text(l10n.tags, style: Theme.of(context).textTheme.labelLarge),
              Wrap(
                spacing: Space.s,
                children: [
                  for (final tag in tags)
                    FilterChip(
                      label: Text(tag),
                      selected: _tag == tag,
                      onSelected: (on) =>
                          setState(() => _tag = on ? tag : null),
                    ),
                ],
              ),
            ],
            const SizedBox(height: Space.m),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      TransactionFilter(text: widget.initial.text),
                    ),
                    child: Text(l10n.filtersClear),
                  ),
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: FilledButton(
                    onPressed: _apply,
                    child: Text(l10n.filtersApply),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Clearable extends StatelessWidget {
  const _Clearable({required this.child, required this.onClear});

  final Widget child;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: child),
      if (onClear != null)
        IconButton(
          tooltip: context.l10n.clear,
          onPressed: onClear,
          icon: const Icon(Icons.close),
        ),
    ],
  );
}
