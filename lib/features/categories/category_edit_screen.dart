import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/appearance_picker.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class CategoryEditScreen extends ConsumerStatefulWidget {
  const CategoryEditScreen({this.id, super.key});

  /// Null creates a category.
  final String? id;

  @override
  ConsumerState<CategoryEditScreen> createState() => _CategoryEditScreenState();
}

class _CategoryEditScreenState extends ConsumerState<CategoryEditScreen> {
  late final Category? _existing = ref
      .read(categoriesProvider)
      .value?[widget.id];
  late final _name = TextEditingController(text: _existing?.name);
  late CategoryKind _kind = _existing?.kind ?? CategoryKind.expense;
  late String? _parent = _existing?.parentId;
  late String _icon = _existing?.icon ?? 'tag';
  late int _color = _existing?.color ?? 0;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _show(AppFailure failure) =>
      showMessage(context, failureText(context.l10n, failure));

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final all = ref.read(categoriesProvider).value ?? const {};
    final result = await ref
        .read(ledgerProvider)
        .categories
        .save(
          Category(
            id: _existing?.id ?? ref.read(idGeneratorProvider)(),
            name: _name.text,
            kind: _kind,
            parentId: _parent,
            icon: _icon,
            color: _color,
            sortOrder: _existing?.sortOrder ?? all.length,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Ok():
        context.pop();
      case Err(:final failure):
        _show(failure);
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: l10n.categoryDeleteTitle(_existing!.name),
      message: l10n.categoryDeleteText,
      action: l10n.delete,
    );
    if (!agreed) return;
    final result = await ref
        .read(ledgerProvider)
        .categories
        .delete(_existing.id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        context.pop();
      case Err(failure: CategoryInUse()):
        await _merge();
      case Err(:final failure):
        _show(failure);
    }
  }

  Future<void> _merge() async {
    final l10n = context.l10n;
    final from = _existing!;
    final all = ref.read(categoriesProvider).value ?? const {};
    final to = await pickCategory(
      context,
      all.values,
      from.kind,
      where: (c) => c.id != from.id,
    );
    if (to == null || !mounted) return;
    final agreed = await confirm(
      context,
      title: l10n.categoryMergeTitle,
      message: l10n.categoryMergeText(from.name, all[to]?.name ?? ''),
      action: l10n.categoryMerge,
    );
    if (!agreed) return;
    final result = await ref.read(ledgerProvider).categories.merge(from.id, to);
    if (!mounted) return;
    switch (result) {
      case Ok():
        context.pop();
      case Err(:final failure):
        _show(failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = ref.watch(categoriesProvider).value ?? const {};
    final hasChildren = all.values.any(
      (c) => c.parentId == _existing?.id && !c.deleted && _existing != null,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? l10n.categoryAdd : l10n.categoryEdit),
        actions: [
          TextButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
        ],
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            if (_existing == null) ...[
              ChoiceBar(
                choices: {
                  CategoryKind.expense: l10n.spending,
                  CategoryKind.income: l10n.income,
                },
                selected: _kind,
                onSelected: (kind) => setState(() {
                  _kind = kind;
                  _parent = null;
                }),
              ),
              const SizedBox(height: Space.m),
            ],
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
            DropdownMenu<String?>(
              // Categories with subcategories stay on the first level.
              enabled: !hasChildren,
              expandedInsets: EdgeInsets.zero,
              label: Text(l10n.categoryParent),
              initialSelection: _parent,
              onSelected: (id) => setState(() => _parent = id),
              dropdownMenuEntries: [
                DropdownMenuEntry(value: null, label: l10n.categoryNoParent),
                for (final c in all.values)
                  if (!c.deleted &&
                      c.kind == _kind &&
                      c.parentId == null &&
                      c.id != _existing?.id)
                    DropdownMenuEntry(value: c.id, label: c.name),
              ],
            ),
            const SizedBox(height: Space.l),
            AppearancePicker(
              icon: _icon,
              color: _color,
              onIcon: (icon) => setState(() => _icon = icon),
              onColor: (color) => setState(() => _color = color),
            ),
            if (_existing != null) ...[
              const SizedBox(height: Space.l),
              OutlinedButton.icon(
                onPressed: _merge,
                icon: const Icon(Icons.merge),
                label: Text(l10n.categoryMerge),
              ),
              TextButton.icon(
                onPressed: _delete,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.delete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
