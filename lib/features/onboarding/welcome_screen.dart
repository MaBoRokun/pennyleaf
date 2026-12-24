import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/preferences.dart';
import '../../domain/currency.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/brand.dart';
import '../../ui/currency_picker.dart';
import '../../ui/failure_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../files/files.dart';

/// First launch. The only question is the main currency, already answered with
/// a guess from the system region.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  Currency? _chosen;
  bool _busy = false;

  Currency get _currency =>
      _chosen ??
      currencyOfRegion(View.of(context).platformDispatcher.locale.countryCode);

  Future<void> _start() async {
    setState(() => _busy = true);
    final result = await ref
        .read(ledgerProvider)
        .settings
        .setUp(_currency, Localizations.localeOf(context).languageCode);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result case Err(:final failure)) {
      showMessage(context, failureText(context.l10n, failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final currency = _currency;
    return Scaffold(
      body: BrandScreen(
        children: [
          Text(
            l10n.welcomeTitle,
            textAlign: TextAlign.center,
            style: text.headlineMedium,
          ),
          const SizedBox(height: Space.s),
          Text(
            l10n.welcomeText,
            textAlign: TextAlign.center,
            style: text.bodyLarge!.copyWith(color: Tokens.of(context).muted),
          ),
          const SizedBox(height: Space.l),
          CurrencyField(
            label: l10n.welcomeCurrency,
            value: currency,
            onChanged: (c) => setState(() => _chosen = c),
          ),
          const SizedBox(height: Space.m),
          FilledButton(
            onPressed: _busy ? null : _start,
            child: Text(l10n.welcomeStart),
          ),
          const SizedBox(height: Space.s),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => ref
                      .read(sessionProvider.notifier)
                      .switchTo(SessionKind.sample),
            child: Text(l10n.welcomeSample),
          ),
          TextButton(
            onPressed: _busy ? null : () => restoreBackup(context, ref),
            child: Text(l10n.welcomeRestore),
          ),
        ],
      ),
    );
  }
}

/// A starting value only; the user can pick any currency.
Currency currencyOfRegion(String? region) => Currency.of(switch (region) {
  'UA' => 'UAH',
  'US' => 'USD',
  'GB' => 'GBP',
  'PL' => 'PLN',
  'CZ' => 'CZK',
  'CH' => 'CHF',
  'CA' => 'CAD',
  'AU' => 'AUD',
  'JP' => 'JPY',
  'IN' => 'INR',
  'TR' => 'TRY',
  'RO' => 'RON',
  'MD' => 'MDL',
  'GE' => 'GEL',
  'KZ' => 'KZT',
  'SE' => 'SEK',
  'NO' => 'NOK',
  'DK' => 'DKK',
  'HU' => 'HUF',
  _ => 'EUR',
});
