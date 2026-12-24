import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/amount_input.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/appearance_picker.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

String accountTypeText(AppLocalizations l10n, AccountType type) =>
    switch (type) {
      AccountType.cash => l10n.accountCash,
      AccountType.card => l10n.accountCard,
      AccountType.savings => l10n.accountSavings,
      AccountType.credit => l10n.accountCredit,
    };

class AccountEditScreen extends ConsumerStatefulWidget {
  const AccountEditScreen({this.id, super.key});

  /// Null creates an account.
  final String? id;

  @override
  ConsumerState<AccountEditScreen> createState() => _AccountEditScreenState();
}

class _AccountEditScreenState extends ConsumerState<AccountEditScreen> {
  late final Account? _existing = ref
      .read(accountsProvider)
      .value
      ?.where((a) => a.account.id == widget.id)
      .firstOrNull
      ?.account;
  late final _name = TextEditingController(text: _existing?.name);
  late final _opening = TextEditingController(
    text: _existing == null || _existing.openingMinor == 0
        ? ''
        : context.format.input(
            Money(_existing.openingMinor, _existing.currency),
          ),
  );
  late AccountType _type = _existing?.type ?? AccountType.card;
  late Currency _currency =
      _existing?.currency ?? ref.read(ledgerSettingsProvider).value!.base;
  late String _icon = _existing?.icon ?? 'card';
  late int _color = _existing?.color ?? 0;
  bool _iconChosen = false;
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final opening = switch (parseAmount(
      _opening.text,
      _currency,
      groupSeparator: context.format.groupSeparator,
    )) {
      AmountValue(:final minor) => minor,
      AmountInvalid(problem: AmountProblem.empty) => 0,
      AmountInvalid() => null,
    };
    if (opening == null) {
      setState(() => _problem = l10n.amountInvalid);
      return;
    }
    setState(() => _saving = true);
    final accounts = ref.read(accountsProvider).value ?? const [];
    final result = await ref
        .read(ledgerProvider)
        .accounts
        .save(
          Account(
            id: _existing?.id ?? ref.read(idGeneratorProvider)(),
            name: _name.text,
            type: _type,
            currency: _currency,
            openingMinor: opening,
            icon: _icon,
            color: _color,
            sortOrder: _existing?.sortOrder ?? accounts.length,
            archived: _existing?.archived ?? false,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Ok():
        context.pop();
      case Err(:final failure):
        showMessage(context, failureText(l10n, failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? l10n.accountAdd : l10n.accountEdit),
        actions: [
          TextButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            TextField(
              controller: _name,
              autofocus: _existing == null,
              maxLength: maxNameLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.name,
                counterText: '',
              ),
            ),
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.s,
              children: [
                for (final type in AccountType.values)
                  ChoiceChip(
                    label: Text(accountTypeText(l10n, type)),
                    selected: _type == type,
                    onSelected: (_) => setState(() {
                      _type = type;
                      if (!_iconChosen) {
                        _icon = switch (type) {
                          AccountType.cash => 'wallet',
                          AccountType.card => 'card',
                          AccountType.savings => 'savings',
                          AccountType.credit => 'credit',
                        };
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: Space.m),
            CurrencyField(
              label: l10n.currency,
              value: _currency,
              onChanged: (c) => setState(() => _currency = c),
            ),
            const SizedBox(height: Space.m),
            TextField(
              controller: _opening,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.openingBalance,
                helperText: _type == AccountType.credit
                    ? l10n.openingBalanceCredit
                    : l10n.openingBalanceHint,
                helperMaxLines: 3,
                errorText: _problem,
                suffixText: _currency.code,
              ),
              onChanged: (_) => setState(() => _problem = null),
            ),
            const SizedBox(height: Space.l),
            AppearancePicker(
              icon: _icon,
              color: _color,
              onIcon: (icon) => setState(() {
                _icon = icon;
                _iconChosen = true;
              }),
              onColor: (color) => setState(() => _color = color),
            ),
          ],
        ),
      ),
    );
  }
}
