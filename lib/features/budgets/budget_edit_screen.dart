import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/amount_input.dart';
import '../../domain/budget.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class BudgetEditScreen extends ConsumerWidget {
  const BudgetEditScreen({this.id, super.key});

  /// Null creates a budget.
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(currentPeriodProvider);
    final views = ref.watch(budgetsProvider(period));
    if (!views.hasValue) return Scaffold(appBar: AppBar());
    final view = views.value!.where((v) => v.budget.id == id).firstOrNull;
    if (id != null && view == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.search_off,
          title: context.l10n.notFoundTitle,
          message: context.l10n.failureNotFound,
        ),
      );
    }
    return _BudgetForm(existing: view?.budget);
  }
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({required this.existing});

  final Budget? existing;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  late final Currency _currency = widget.existing == null
      ? ref.read(ledgerSettingsProvider).value!.base
      : Currency.of(widget.existing!.currencyCode);
  late final _amount = TextEditingController(
    text: switch (widget.existing?.limitIn(ref.read(currentPeriodProvider))) {
      final int minor => context.format.input(Money(minor, _currency)),
      null => '',
    },
  );
  late String? _category = widget.existing?.categoryId;
  late bool _rollover = widget.existing?.rollover ?? false;
  bool _saving = false;
  bool _invalid = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final parsed = parseAmount(
      _amount.text,
      _currency,
      groupSeparator: context.format.groupSeparator,
    );
    if (parsed is! AmountValue || parsed.minor <= 0) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _saving = true);
    final result = await ref
        .read(ledgerProvider)
        .planning
        .saveBudget(
          id: widget.existing?.id,
          categoryId: _category,
          currency: _currency,
          rollover: _rollover,
          period: ref.read(currentPeriodProvider),
          minor: parsed.minor,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Ok():
        context.pop();
      case Err(:final failure):
        showMessage(context, failureText(context.l10n, failure));
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: l10n.budgetDeleteTitle,
      message: l10n.budgetDeleteText,
      action: l10n.delete,
    );
    if (!agreed) return;
    final result = await ref
        .read(ledgerProvider)
        .planning
        .deleteBudget(widget.existing!.id);
    if (mounted && succeeded(context, result)) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final categories = ref.watch(categoriesProvider).value ?? const {};
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? l10n.budgetAdd : l10n.budgetEdit),
        actions: [
          TextButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            Wrap(
              spacing: Space.s,
              children: [
                ChoiceChip(
                  label: Text(l10n.budgetOverall),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                ChoiceChip(
                  label: Text(
                    categories[_category]?.name ?? l10n.budgetForCategory,
                  ),
                  selected: _category != null,
                  onSelected: (_) async {
                    final id = await pickCategory(
                      context,
                      categories.values,
                      CategoryKind.expense,
                    );
                    if (id != null) setState(() => _category = id);
                  },
                ),
              ],
            ),
            const SizedBox(height: Space.m),
            TextField(
              controller: _amount,
              autofocus: widget.existing == null,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() => _invalid = false),
              decoration: InputDecoration(
                labelText: l10n.budgetLimit,
                suffixText: _currency.code,
                errorText: _invalid ? l10n.budgetLimitInvalid : null,
                helperText: widget.existing == null
                    ? null
                    : l10n.budgetLimitHint,
                helperMaxLines: 3,
              ),
            ),
            const SizedBox(height: Space.s),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.budgetRollover),
              subtitle: Text(l10n.budgetRolloverText),
              value: _rollover,
              onChanged: (v) => setState(() => _rollover = v),
            ),
            if (widget.existing != null)
              TextButton.icon(
                onPressed: _delete,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.budgetDelete),
              ),
          ],
        ),
      ),
    );
  }
}
