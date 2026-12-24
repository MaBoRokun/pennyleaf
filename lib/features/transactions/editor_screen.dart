import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/amount_input.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'category_grid.dart';
import 'editor_controller.dart';
import 'editor_state.dart';
import 'keypad.dart';
import 'repeat_section.dart';
import 'split_screen.dart';

/// Creates or edits a transaction or a recurring rule.
class EditorScreen extends ConsumerWidget {
  const EditorScreen({required this.args, super.key});

  final EditorArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(editorProvider(args));
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    if (state.hasError) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.search_off,
          title: l10n.notFoundTitle,
          message: l10n.failureNotFound,
        ),
      );
    }
    if (!state.hasValue || !accounts.hasValue || !categories.hasValue) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.loading),
        ),
      );
    }
    if (accounts.value!.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.addTransaction)),
        body: EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: l10n.accountsEmptyTitle,
          message: l10n.accountsEmptyText,
          action: l10n.accountAdd,
          onAction: () => context.push(Routes.newAccount),
        ),
      );
    }
    return _EditorForm(
      args: args,
      state: state.value!,
      accounts: {for (final a in accounts.value!) a.account.id: a.account},
    );
  }
}

class _EditorForm extends ConsumerStatefulWidget {
  const _EditorForm({
    required this.args,
    required this.state,
    required this.accounts,
  });

  final EditorArgs args;
  final EditorState state;
  final Map<String, Account> accounts;

  @override
  ConsumerState<_EditorForm> createState() => _EditorFormState();
}

class _EditorFormState extends ConsumerState<_EditorForm> {
  late final _payee = TextEditingController(text: widget.state.payee);
  late final _note = TextEditingController(text: widget.state.note);
  late final _tags = TextEditingController(text: widget.state.tags.join(', '));
  final _payeeFocus = FocusNode();

  /// Shown above the button. A snack bar would cover it.
  String? _problem;

  @override
  void didUpdateWidget(_EditorForm old) {
    super.didUpdateWidget(old);
    // A change may have fixed it.
    if (old.state != widget.state && !widget.state.saving) _problem = null;
  }

  EditorState get _state => widget.state;
  EditorController get _controller =>
      ref.read(editorProvider(widget.args).notifier);

  @override
  void dispose() {
    _payee.dispose();
    _note.dispose();
    _tags.dispose();
    _payeeFocus.dispose();
    super.dispose();
  }

  Currency get _currency =>
      widget.accounts[_state.accountId]?.currency ??
      widget.accounts.values.first.currency;

  Currency? get _toCurrency => widget.accounts[_state.toAccountId]?.currency;

  bool get _needsReceived =>
      _state.isTransfer && _toCurrency != null && _toCurrency != _currency;

  Currency get _activeCurrency =>
      _state.field == AmountField.received && _needsReceived
      ? _toCurrency!
      : _currency;

  Future<void> _save() async {
    final failure = await _controller.save();
    if (!mounted) return;
    if (failure == null) {
      unawaited(HapticFeedback.mediumImpact());
      _leave();
    } else if (failure is! Cancelled) {
      setState(() => _problem = failureText(context.l10n, failure));
    }
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.home);

  Future<void> _tryLeave() async {
    final l10n = context.l10n;
    if (_state.changed) {
      final discard = await confirm(
        context,
        title: l10n.discardTitle,
        message: l10n.discardText,
        action: l10n.discard,
      );
      if (!discard || !mounted) return;
    }
    await _controller.discardDraft();
    if (mounted) _leave();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final transactions = ref.read(ledgerProvider).transactions;
    final messenger = ScaffoldMessenger.of(context);
    final result = await transactions.delete(_state.id);
    if (!mounted || !succeeded(context, result)) return;
    await _controller.discardDraft();
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.transactionDeleted),
          persist: false,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => transactions.restore(_state.id),
          ),
        ),
      );
    _leave();
  }

  Future<void> _paste() async {
    final l10n = context.l10n;
    final group = context.format.groupSeparator;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final pasted = _controller.paste(data?.text ?? '', _activeCurrency, group);
    if (!pasted) showMessage(context, l10n.pasteFailed);
  }

  Future<void> _pickDate() async {
    final date = await pickDate(context, _state.date);
    if (date != null) _controller.change((s) => s.copyWith(date: date));
  }

  Future<void> _pickAccount({required bool receiver}) async {
    final id = await pickAccount(
      context,
      widget.accounts.values.where((a) => !a.archived),
      title: receiver ? context.l10n.toAccount : context.l10n.account,
    );
    if (id == null) return;
    _controller.change((s) {
      if (receiver) return s.copyWith(toAccountId: () => id);
      final sameAsReceiver = id == s.toAccountId;
      return s.copyWith(
        accountId: id,
        // Choosing the receiver as the sender swaps them.
        toAccountId: sameAsReceiver ? () => s.accountId : null,
      );
    });
  }

  Future<void> _split() async {
    final minor = _state.minor(_currency);
    if (minor == null || minor == 0) {
      showMessage(context, context.l10n.splitNeedsAmount);
      return;
    }
    final total = _state.sign * minor;
    final splits = await Navigator.of(context).push<List<SplitPart>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SplitScreen(
          total: Money(total, _currency),
          kind: _kindOfCategories,
          initial: _state.splits.isNotEmpty
              ? _state.scaledSplits(minor, _currency)
              : [
                  if (_state.categoryId case final id?)
                    (categoryId: id, minor: total),
                ],
        ),
      ),
    );
    if (splits == null) return;
    _controller.change(
      (s) => splits.length == 1
          ? s.copyWith(
              categoryId: () => splits.single.categoryId,
              splits: const [],
            )
          : s.copyWith(categoryId: () => null, splits: splits),
    );
  }

  CategoryKind get _kindOfCategories => _state.kind == TransactionKind.income
      ? CategoryKind.income
      : CategoryKind.expense;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRule = widget.args.isRule;
    final title = isRule
        ? (_state.isNew ? l10n.ruleNew : l10n.ruleEdit)
        : (_state.isNew ? l10n.addTransaction : l10n.editTransaction);
    return PopScope(
      canPop: !_state.changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _tryLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: _tryLeave),
          title: Text(title),
          actions: [
            if (!_state.isNew && !isRule)
              IconButton(
                tooltip: l10n.duplicate,
                icon: const Icon(Icons.copy_outlined),
                onPressed: () => context.pushReplacement(
                  Routes.newTransaction(copyOf: _state.id),
                ),
              ),
            if (!_state.isNew && !isRule)
              IconButton(
                tooltip: l10n.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete,
              ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final beside =
                  constraints.maxWidth >= 600 && constraints.maxHeight < 900;
              final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
              if (beside) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _form()),
                    if (!typing)
                      SizedBox(
                        width: 320,
                        child: SingleChildScrollView(
                          child: Column(children: [_keypad(), _saveBar()]),
                        ),
                      ),
                  ],
                );
              }
              // With large text a fixed keypad would leave no room for the
              // form. It then scrolls along, right below the amount.
              final scrolls =
                  constraints.maxHeight < 560 ||
                  MediaQuery.textScalerOf(context).scale(10) > 15;
              return Column(
                children: [
                  Expanded(
                    child: _form(keypad: scrolls && !typing ? _keypad() : null),
                  ),
                  if (!scrolls && !typing) ContentWidth(child: _keypad()),
                  if (!typing) ContentWidth(child: _saveBar()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _keypad() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.s),
    child: AmountKeypad(
      hasDecimals: _activeCurrency.decimals > 0,
      onKey: (key) => _controller.pressKey(key, _activeCurrency),
      onClear: _controller.clearAmount,
    ),
  );

  Widget _saveBar() => Padding(
    padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.s),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_problem case final problem?)
          Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                problem,
                textAlign: TextAlign.center,
                style: TextStyle(color: Tokens.of(context).danger),
              ),
            ),
          ),
        const SizedBox(height: Space.xs),
        FilledButton(
          onPressed: _state.saving ? null : _save,
          child: Text(context.l10n.save),
        ),
      ],
    ),
  );

  Widget _form({Widget? keypad}) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.m),
      children: [
        if (_state.restored)
          _Restored(
            onDiscard: () async {
              await _controller.discardDraft();
              ref.invalidate(editorProvider(widget.args));
            },
          ),
        if (_state.kind != TransactionKind.adjustment)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: ChoiceBar(
              choices: {
                TransactionKind.expense: l10n.kindExpense,
                TransactionKind.income: l10n.kindIncome,
                if (widget.accounts.length > 1)
                  TransactionKind.transfer: l10n.kindTransfer,
              },
              selected: _state.kind,
              onSelected: _controller.setKind,
            ),
          ),
        _AmountDisplay(
          text: _state.amountText,
          currency: _currency,
          sign: _state.isTransfer ? 0 : _state.sign,
          active: !_needsReceived || _state.field == AmountField.amount,
          label: _needsReceived ? l10n.amountSent : l10n.amount,
          onTap: () =>
              _controller.change((s) => s.copyWith(field: AmountField.amount)),
          onPaste: _paste,
        ),
        if (_needsReceived)
          _AmountDisplay(
            text: _state.receivedText,
            currency: _toCurrency!,
            sign: 0,
            active: _state.field == AmountField.received,
            label: l10n.amountReceived,
            onTap: () => _controller.change(
              (s) => s.copyWith(field: AmountField.received),
            ),
            onPaste: _paste,
          ),
        ?keypad,
        _chips(),
        if (_state.hasCategory) _categorySection(),
        if (widget.args.isRule || _state.repeat != null)
          RepeatSection(
            value: _state.repeat!,
            start: _state.date,
            onChanged: (r) =>
                _controller.change((s) => s.copyWith(repeat: () => r)),
            onRemove: widget.args.isRule
                ? null
                : () =>
                      _controller.change((s) => s.copyWith(repeat: () => null)),
          ),
        _details(),
      ],
    );
  }

  Widget _chips() {
    final l10n = context.l10n;
    final account = widget.accounts[_state.accountId];
    final receiver = widget.accounts[_state.toAccountId];
    final today = ref.watch(todayProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: Wrap(
        spacing: Space.s,
        runSpacing: Space.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionChip(
            avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
            label: Text(account?.name ?? l10n.chooseAccount),
            tooltip: _state.isTransfer ? l10n.fromAccount : l10n.account,
            onPressed: () => _pickAccount(receiver: false),
          ),
          if (_state.isTransfer) ...[
            IconButton(
              tooltip: l10n.swapAccounts,
              onPressed: _controller.swapAccounts,
              icon: const Icon(Icons.arrow_forward),
            ),
            ActionChip(
              label: Text(receiver?.name ?? l10n.chooseReceiver),
              tooltip: l10n.toAccount,
              onPressed: () => _pickAccount(receiver: true),
            ),
          ],
          ActionChip(
            avatar: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              _state.date == today
                  ? l10n.today
                  : _state.date == today.addDays(-1)
                  ? l10n.yesterday
                  : context.format.date(_state.date),
            ),
            tooltip: l10n.date,
            onPressed: _pickDate,
          ),
          if (!widget.args.isRule && _state.isNew && _state.repeat == null)
            ActionChip(
              avatar: const Icon(Icons.autorenew, size: 18),
              label: Text(l10n.repeat),
              onPressed: () => _controller.change(
                (s) => s.copyWith(repeat: () => const RepeatInput()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _categorySection() {
    final l10n = context.l10n;
    final categories = ref.watch(categoriesProvider).value ?? const {};
    if (_state.splits.isNotEmpty) {
      final minor = _state.minor(_currency) ?? 0;
      final parts = _state.scaledSplits(minor, _currency);
      return Column(
        children: [
          SectionHeader(l10n.splitTitle, action: l10n.edit, onAction: _split),
          for (final part in minor == 0 ? _state.splits : parts)
            AmountRow(
              leading: IconBadge(
                icon: categories[part.categoryId]?.icon ?? 'tag',
                color: categories[part.categoryId]?.color ?? 9,
              ),
              title: categories[part.categoryId]?.name ?? '',
              trailing: AmountText(Money(part.minor, _currency)),
              onTap: _split,
            ),
        ],
      );
    }
    return Column(
      children: [
        SectionHeader(l10n.category, action: l10n.split, onAction: _split),
        CategoryGrid(
          categories: categories,
          kind: _kindOfCategories,
          selected: _state.categoryId,
          onSelected: (id) =>
              _controller.change((s) => s.copyWith(categoryId: () => id)),
        ),
      ],
    );
  }

  Widget _details() {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_state.hasCategory) ...[
            RawAutocomplete<String>(
              textEditingController: _payee,
              focusNode: _payeeFocus,
              optionsBuilder: (value) => value.text.trim().isEmpty
                  ? const <String>[]
                  : ref
                        .read(ledgerProvider)
                        .transactions
                        .payees(value.text.trim()),
              onSelected: (text) =>
                  _controller.change((s) => s.copyWith(payee: text)),
              fieldViewBuilder: (context, controller, focus, submit) =>
                  TextField(
                    controller: controller,
                    focusNode: focus,
                    maxLength: maxPayeeLength,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.payee,
                      counterText: '',
                    ),
                    onChanged: (text) =>
                        _controller.change((s) => s.copyWith(payee: text)),
                  ),
              optionsViewBuilder: (context, select, options) => Align(
                alignment: AlignmentDirectional.topStart,
                child: Material(
                  elevation: 3,
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 360,
                      maxHeight: 240,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final option in options)
                          ListTile(
                            title: Text(option),
                            onTap: () => select(option),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s),
          ],
          TextField(
            controller: _note,
            maxLength: maxNoteLength,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l10n.note, counterText: ''),
            onChanged: (text) =>
                _controller.change((s) => s.copyWith(note: text)),
          ),
          const SizedBox(height: Space.s),
          TextField(
            controller: _tags,
            decoration: InputDecoration(
              labelText: l10n.tags,
              helperText: l10n.tagsHint,
            ),
            onChanged: (text) =>
                _controller.change((s) => s.copyWith(tags: splitTags(text))),
          ),
          if (_state.hasCategory)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _state.kind == TransactionKind.income
                    ? l10n.incomeReturned
                    : l10n.refund,
              ),
              subtitle: Text(
                _state.kind == TransactionKind.income
                    ? l10n.incomeReturnedHint
                    : l10n.refundHint,
              ),
              value: _state.refund,
              onChanged: (value) => _controller.change(
                (s) => s.copyWith(
                  refund: value,
                  splits: [
                    for (final p in s.splits)
                      (categoryId: p.categoryId, minor: -p.minor),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Unique, trimmed, non-empty tags in the order they were typed.
List<String> splitTags(String text) => {
  for (final tag in text.split(RegExp('[,;]')))
    if (tag.trim().isNotEmpty) tag.trim(),
}.toList();

class _Restored extends StatelessWidget {
  const _Restored({required this.onDiscard});

  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.s, Space.s),
    child: Row(
      children: [
        const Icon(Icons.history, size: 20),
        const SizedBox(width: Space.s),
        Expanded(child: Text(context.l10n.draftRestored)),
        TextButton(onPressed: onDiscard, child: Text(context.l10n.discard)),
      ],
    ),
  );
}

/// The amount as typed, and its result when it is a calculation.
class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({
    required this.text,
    required this.currency,
    required this.sign,
    required this.active,
    required this.label,
    required this.onTap,
    required this.onPaste,
  });

  final String text;
  final Currency currency;

  /// 0 shows no sign.
  final int sign;
  final bool active;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format = context.format;
    final theme = Theme.of(context);
    final tokens = Tokens.of(context);
    final calculation = text.contains(RegExp(r'[÷×+\-]'));
    final result = parseAmount(text, currency);
    final shown = text.isEmpty
        ? '0'
        : text
              .replaceAll('.', format.decimalSeparator)
              .replaceAll('-', ' \u2212 ')
              .replaceAllMapped(RegExp('[÷×+]'), (m) => ' ${m[0]} ');
    final mark = switch (sign) {
      > 0 => '+',
      < 0 => '\u2212',
      _ => '',
    };
    final summary = switch (result) {
      AmountValue(:final minor) => format.money(
        Money(sign < 0 ? -minor : minor, currency),
      ),
      AmountInvalid(problem: AmountProblem.divisionByZero) =>
        l10n.amountDivisionByZero,
      AmountInvalid(problem: AmountProblem.tooLarge) =>
        l10n.problemAmountTooLarge,
      AmountInvalid() => null,
    };
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: label,
      value: summary ?? shown,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onPaste,
      onLongPressHint: l10n.paste,
      child: InkWell(
        onTap: onTap,
        onLongPress: onPaste,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.m,
            Space.m,
            Space.m,
            Space.s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: tokens.muted,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // A calculation shows its currency in the result below.
                  calculation
                      ? shown
                      : format.symbolFirst
                      ? '$mark${format.symbol(currency)}$shown'
                      : '$mark$shown\u00A0${format.symbol(currency)}',
                  style: theme.textTheme.displaySmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabularFigures,
                    color: text.isEmpty || !active
                        ? tokens.muted
                        : sign > 0
                        ? tokens.income
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (calculation)
                Text(
                  summary == null ? ' ' : '= $summary',
                  style: theme.textTheme.titleMedium!.copyWith(
                    color: tokens.muted,
                    fontFeatures: tabularFigures,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
