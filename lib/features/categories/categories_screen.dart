import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/entities.dart';
import '../../l10n/l10n.dart';
import '../../ui/async_view.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.categories),
          actions: [
            IconButton(
              tooltip: l10n.categoryAdd,
              onPressed: () => context.push(Routes.newCategory),
              icon: const Icon(Icons.add),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.spending),
              Tab(text: l10n.income),
            ],
          ),
        ),
        body: AsyncView(
          value: ref.watch(categoriesProvider),
          builder: (categories) => TabBarView(
            children: [
              for (final kind in CategoryKind.values)
                _CategoryList([
                  for (final c in categories.values)
                    if (!c.deleted && c.kind == kind) c,
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList(this.categories);

  final List<Category> categories;

  @override
  Widget build(BuildContext context) => categories.isEmpty
      ? EmptyState(
          icon: Icons.sell_outlined,
          title: context.l10n.categoriesEmptyTitle,
          message: context.l10n.categoriesEmptyText,
          action: context.l10n.categoryAdd,
          onAction: () => context.push(Routes.newCategory),
        )
      : ContentWidth(
          child: ListView(
            children: [
              for (final parent in categories)
                if (parent.parentId == null) ...[
                  _tile(context, parent, Space.m),
                  for (final child in categories)
                    if (child.parentId == parent.id)
                      _tile(context, child, Space.xl + Space.l),
                ],
            ],
          ),
        );

  Widget _tile(BuildContext context, Category c, double start) => ListTile(
    contentPadding: EdgeInsetsDirectional.only(start: start, end: Space.m),
    leading: IconBadge(icon: c.icon, color: c.color),
    title: Text(c.name),
    onTap: () => context.push(Routes.category(c.id)),
  );
}
