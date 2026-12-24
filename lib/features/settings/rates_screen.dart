import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/repositories/accounts_repository.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Exchange rates that the user enters. A rate applies from its date until a
/// newer one.
class RatesScreen extends ConsumerWidget {
  const RatesScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final base = ref.read(ledgerSettingsProvider).value!.base;
    final used = {
      for (final a
          in ref.read(accountsProvider).value ?? const <AccountBalance>[])
        a.account.currency,
    }..remove(base);
    final rate = await showDialog<ExchangeRate>(
      context: context,
      builder: (_) => _RateDialog(
        base: base,
        suggestion:
            used.firstOrNull ?? Currency.of(base.code == 'USD' ? 'EUR' : 'USD'),
        today: ref.read(todayProvider),
      ),
    );
    if (rate == null) return;
    final result = await ref.read(ledgerProvider).planning.saveRate(rate);
    if (result case Err(:final failure) when context.mounted) {
      showMessage(context, failureText(context.l10n, failure));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.rates),
        actions: [
          IconButton(
            tooltip: l10n.rateAdd,
            onPressed: () => _add(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(ratesProvider),
        builder: (rates) => rates.isEmpty
            ? EmptyState(
                icon: Icons.currency_exchange,
                title: l10n.ratesEmptyTitle,
                message: l10n.ratesEmptyText,
                action: l10n.rateAdd,
                onAction: () => _add(context, ref),
              )
            : ContentWidth(
                child: ListView(
                  children: [
                    for (final r in rates)
                      ListTile(
                        title: Text(
                          l10n.rateLine(
                            r.from.code,
                            '${r.rate}'.replaceAll(
                              '.',
                              context.format.decimalSeparator,
                            ),
                            r.to.code,
                          ),
                        ),
                        subtitle: Text(
                          l10n.rateSince(context.format.date(r.date)),
                        ),
                        trailing: IconButton(
                          tooltip: l10n.delete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final planning = ref.read(ledgerProvider).planning;
                            final result = await planning.deleteRate(r);
                            if (!context.mounted ||
                                !succeeded(context, result)) {
                              return;
                            }
                            showMessage(
                              context,
                              l10n.rateDeleted,
                              action: l10n.undo,
                              onAction: () => planning.saveRate(r),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RateDialog extends StatefulWidget {
  const _RateDialog({
    required this.base,
    required this.suggestion,
    required this.today,
  });

  final Currency base;
  final Currency suggestion;
  final CalendarDate today;

  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  late Currency _from = widget.suggestion;
  late CalendarDate _date = widget.today;
  final _value = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _submit() {
    final rate = Rate.tryParse(_value.text);
    if (rate == null || _from == widget.base) {
      setState(
        () => _problem = rate == null
            ? context.l10n.rateInvalid
            : context.l10n.rateSameCurrency,
      );
      return;
    }
    Navigator.pop(
      context,
      ExchangeRate(from: _from, to: widget.base, date: _date, rate: rate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.rateAdd),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CurrencyField(
              label: l10n.currency,
              value: _from,
              onChanged: (c) => setState(() {
                _from = c;
                _problem = null;
              }),
            ),
            const SizedBox(height: Space.s),
            TextField(
              controller: _value,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.rateValue(_from.code, widget.base.code),
                errorText: _problem,
                errorMaxLines: 3,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: Space.s),
            PickerField(
              label: l10n.rateFrom,
              value: context.format.date(_date),
              onTap: () async {
                final date = await pickDate(context, _date);
                if (date != null) setState(() => _date = date);
              },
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
