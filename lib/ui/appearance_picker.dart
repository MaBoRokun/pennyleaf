import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'icons.dart';
import 'theme.dart';

/// Color and icon of an account or a category.
class AppearancePicker extends StatelessWidget {
  const AppearancePicker({
    required this.icon,
    required this.color,
    required this.onIcon,
    required this.onColor,
    super.key,
  });

  final String icon;
  final int color;
  final ValueChanged<String> onIcon;
  final ValueChanged<int> onColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = Tokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = Theme.of(context).textTheme.labelLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.color, style: label),
        Wrap(
          children: [
            for (final (i, hue) in tokens.categories.indexed)
              _Option(
                label: l10n.colorNumber('${i + 1}'),
                selected: i == color,
                onTap: () => onColor(i),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: hue, shape: BoxShape.circle),
                  child: i == color
                      ? Icon(Icons.check, size: 20, color: scheme.surface)
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.m),
        Text(l10n.icon, style: label),
        Wrap(
          children: [
            for (final (i, name) in iconNames.indexed)
              _Option(
                label: l10n.iconNumber('${i + 1}'),
                selected: name == icon,
                onTap: () => onIcon(name),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: name == icon ? scheme.primaryContainer : null,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Icon(iconFor(name), size: 22),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 26,
      child: SizedBox(width: 48, height: 48, child: Center(child: child)),
    ),
  );
}
