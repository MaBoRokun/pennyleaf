import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/amount_input.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme.dart';

/// Digits, the decimal separator and the four operators.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    required this.onKey,
    required this.onClear,
    required this.hasDecimals,
    super.key,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onClear;
  final bool hasDecimals;

  static const _rows = [
    ['7', '8', '9', '÷'],
    ['4', '5', '6', '×'],
    ['1', '2', '3', '-'],
    [AmountKey.separator, '0', AmountKey.backspace, '+'],
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in _rows)
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: _Key(
                    label: switch (key) {
                      AmountKey.separator => context.format.decimalSeparator,
                      '-' => '\u2212',
                      _ => key,
                    },
                    semantics: switch (key) {
                      AmountKey.separator => l10n.keySeparator,
                      AmountKey.backspace => l10n.keyBackspace,
                      '÷' => l10n.keyDivide,
                      '×' => l10n.keyMultiply,
                      '-' => l10n.keyMinus,
                      '+' => l10n.keyPlus,
                      _ => key,
                    },
                    icon: key == AmountKey.backspace
                        ? Icons.backspace_outlined
                        : null,
                    emphasized: AmountKey.operators.contains(key),
                    onTap: key == AmountKey.separator && !hasDecimals
                        ? null
                        : () => onKey(key),
                    onLongPress: key == AmountKey.backspace ? onClear : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.semantics,
    required this.icon,
    required this.emphasized,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final String semantics;
  final IconData? icon;
  final bool emphasized;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = onTap == null
        ? theme.disabledColor
        : emphasized
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semantics,
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: emphasized
              ? theme.colorScheme.surfaceContainerHigh
              : theme.colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          child: InkWell(
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            onLongPress: onLongPress,
            child: SizedBox(
              height: 50,
              child: Center(
                child: icon == null
                    ? Text(
                        label,
                        // The key has a fixed size and its digit is already
                        // large, so it grows less than body text.
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.4),
                        style: theme.textTheme.titleLarge!.copyWith(
                          color: color,
                          fontFeatures: tabularFigures,
                        ),
                      )
                    : Icon(icon, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
