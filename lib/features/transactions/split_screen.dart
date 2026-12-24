import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/amount_input.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Divides [total] between categories. It can only be closed with "Done" when
/// the parts add up, so a mismatch cannot leave this screen.
class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({
    required this.total,
    required this.kind,
    required this.initial,
    super.key,
  });

  final Money total;
  final CategoryKind kind;
  final List<SplitPart> initial;

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _Part {
  _Part(this.categoryId, String text)
    : controller = TextEditingController(text: text);

  String? categoryId;
  final TextEditingController controller;
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  late final List<_Part> _parts = [
    for (final s in widget.initial)
      _Part(s.categoryId, _text(s.minor * widget.total.minor.sign)),
    for (var i = widget.initial.length; i < 2; i++) _Part(null, ''),
  ];

  String _text(int minor) =>
      context.format.input(Money(minor, widget.total.currency));

  @override
  void dispose() {
    for (final p in _parts) {
      p.controller.dispose();
    }
    super.dispose();
  }

  int? _minor(_Part part) => switch (parseAmount(
    part.controller.text,
    widget.total.currency,
    groupSeparator: context.format.groupSeparator,
  )) {
    AmountValue(:final minor) when minor >= 0 => minor,
    AmountInvalid(problem: AmountProblem.empty) => 0,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final categories = ref.watch(categoriesProvider).value ?? const {};
    final amounts = [for (final p in _parts) _minor(p)];
    final valid = !amounts.contains(null);
    final int? rest = valid
        ? widget.total.minor.abs() -
              amounts.nonNulls.fold<int>(0, (sum, a) => sum + a)
        : null;
    final complete =
        rest == 0 &&
        _parts.every((p) => p.categoryId != null) &&
        !amounts.contains(0);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.splitTitle),
        actions: [
          TextButton(
            onPressed: complete
                ? () => Navigator.pop(context, [
                    for (final (i, p) in _parts.indexed)
                      (
                        categoryId: p.categoryId!,
                        minor: amounts[i]! * widget.total.minor.sign,
                      ),
                  ])
                : null,
            child: Text(l10n.done),
          ),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            Text(l10n.splitTotal(context.format.money(widget.total.abs()))),
            const SizedBox(height: Space.m),
            for (final (i, part) in _parts.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s),
                child: _PartLayout(
                  category: PickerField(
                    label: l10n.category,
                    value:
                        categories[part.categoryId]?.name ??
                        l10n.chooseCategory,
                    onTap: () async {
                      final id = await pickCategory(
                        context,
                        categories.values,
                        widget.kind,
                      );
                      if (id != null) setState(() => part.categoryId = id);
                    },
                  ),
                  amount: TextField(
                    controller: part.controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontFeatures: tabularFigures),
                    decoration: InputDecoration(
                      labelText: l10n.amount,
                      errorText: amounts[i] == null ? l10n.amountInvalid : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  remove: IconButton(
                    tooltip: l10n.splitRemove,
                    onPressed: _parts.length < 2
                        ? null
                        : () => setState(
                            () => _parts.removeAt(i).controller.dispose(),
                          ),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ),
              ),
            Wrap(
              spacing: Space.s,
              children: [
                TextButton.icon(
                  onPressed: _parts.length >= maxSplits
                      ? null
                      : () => setState(
                          () => _parts.add(
                            _Part(
                              null,
                              rest == null || rest <= 0 ? '' : _text(rest),
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.splitAdd),
                ),
                if (rest != null && rest != 0)
                  TextButton(
                    onPressed: () => setState(() {
                      final last = _parts.last;
                      last.controller.text = _text((_minor(last) ?? 0) + rest);
                    }),
                    child: Text(l10n.splitFillRest),
                  ),
              ],
            ),
            const SizedBox(height: Space.s),
            Semantics(
              liveRegion: true,
              child: Text(
                rest == null
                    ? l10n.amountInvalid
                    : rest == 0
                    ? l10n.splitComplete
                    : l10n.splitRest(
                        context.format.money(
                          Money(rest, widget.total.currency),
                        ),
                      ),
                style: TextStyle(
                  color: rest == 0
                      ? Tokens.of(context).income
                      : Tokens.of(context).warning,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartLayout extends StatelessWidget {
  const _PartLayout({
    required this.category,
    required this.amount,
    required this.remove,
  });

  final Widget category;
  final Widget amount;
  final Widget remove;

  @override
  Widget build(BuildContext context) {
    // Side by side, large text would cut the name of the category.
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          category,
          const SizedBox(height: Space.s),
          Row(
            children: [
              Expanded(child: amount),
              remove,
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(flex: 3, child: category),
        const SizedBox(width: Space.s),
        Expanded(flex: 2, child: amount),
        remove,
      ],
    );
  }
}
