import 'package:material_ui/material_ui.dart';

import '../../domain/entities.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';

/// Main categories as chips. Choosing one that has subcategories shows those
/// below; the main category itself stays a valid choice.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    required this.categories,
    required this.kind,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final Map<String, Category> categories;
  final CategoryKind kind;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final active = [
      for (final c in categories.values)
        if (!c.deleted && c.kind == kind) c,
    ];
    final current = categories[selected];
    final open = current?.parentId ?? current?.id;
    final children = [
      for (final c in active)
        if (open != null && c.parentId == open) c,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            children: [
              for (final c in active)
                if (c.parentId == null) _chip(context, c, c.id == open),
            ],
          ),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            alignment: Alignment.topLeft,
            child: children.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: Space.m,
                      top: Space.xs,
                    ),
                    child: Wrap(
                      spacing: Space.s,
                      runSpacing: Space.xs,
                      children: [
                        for (final c in children)
                          _chip(context, c, c.id == selected),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, Category c, bool isSelected) {
    final scheme = Theme.of(context).colorScheme;
    final hue = Tokens.of(context).category(c.color);
    return ChoiceChip(
      showCheckmark: false,
      avatar: Icon(
        iconFor(c.icon),
        size: 18,
        color: isSelected
            ? scheme.onPrimaryContainer
            : Color.lerp(hue, scheme.onSurface, 0.3),
      ),
      label: Text(c.name),
      selected: isSelected,
      selectedColor: scheme.primaryContainer,
      onSelected: (_) => onSelected(c.id),
    );
  }
}
