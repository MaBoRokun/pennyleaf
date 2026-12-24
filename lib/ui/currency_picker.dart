import 'package:material_ui/material_ui.dart';

import '../domain/currency.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// Looks like a text field and opens a searchable list.
class CurrencyField extends StatelessWidget {
  const CurrencyField({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final Currency value;

  /// Null makes the field read-only.
  final ValueChanged<Currency>? onChanged;

  @override
  Widget build(BuildContext context) => PickerField(
    label: label,
    value: '${value.code}  ${context.format.symbol(value)}',
    onTap: onChanged == null
        ? null
        : () async {
            final chosen = await pickCurrency(context);
            if (chosen != null) onChanged!(chosen);
          },
  );
}

/// A read-only field that opens a picker.
class PickerField extends StatelessWidget {
  const PickerField({
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final Widget? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon,
          enabled: onTap != null,
          suffixIcon: onTap == null
              ? const Icon(Icons.lock_outline)
              : const Icon(Icons.expand_more),
        ),
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    ),
  );
}

Future<Currency?> pickCurrency(BuildContext context) =>
    showModalBottomSheet<Currency>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CurrencySheet(),
    );

class _CurrencySheet extends StatefulWidget {
  const _CurrencySheet();

  @override
  State<_CurrencySheet> createState() => _CurrencySheetState();
}

class _CurrencySheetState extends State<_CurrencySheet> {
  static const _common = ['UAH', 'USD', 'EUR', 'PLN', 'GBP'];
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final format = context.format;
    final query = _query.trim().toLowerCase();
    final all = [
      for (final code in _common) Currency.of(code),
      ...Currency.all.where((c) => !_common.contains(c.code)),
    ];
    final found = [
      for (final c in all)
        if (c.code.toLowerCase().contains(query) ||
            format.symbol(c).toLowerCase().contains(query))
          c,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: TextField(
                decoration: InputDecoration(
                  hintText: context.l10n.currencySearch,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (text) => setState(() => _query = text),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: found.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(found[i].code),
                  trailing: Text(format.symbol(found[i])),
                  onTap: () => Navigator.pop(context, found[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
