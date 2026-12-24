import 'package:material_ui/material_ui.dart';

import '../domain/calendar_date.dart';
import '../domain/entities.dart';
import '../l10n/l10n.dart';
import 'theme.dart';
import 'widgets.dart';

export 'currency_picker.dart';

/// Earliest and latest dates that a person can reasonably mean.
final _firstDate = CalendarDate(1990, 1, 1);
final _lastDate = CalendarDate(2100, 12, 31);

Future<CalendarDate?> pickDate(
  BuildContext context,
  CalendarDate initial, {
  CalendarDate? first,
}) async {
  final start = first ?? _firstDate;
  final date = await showDatePicker(
    context: context,
    initialDate: (initial < start ? start : initial).toLocalDateTime(),
    firstDate: start.toLocalDateTime(),
    lastDate: _lastDate.toLocalDateTime(),
  );
  return date == null ? null : CalendarDate.of(date);
}

Future<DateRange?> pickRange(BuildContext context, DateRange? initial) async {
  final range = await showDateRangePicker(
    context: context,
    firstDate: _firstDate.toLocalDateTime(),
    lastDate: _lastDate.toLocalDateTime(),
    initialDateRange: initial == null
        ? null
        : DateTimeRange(
            start: initial.start.toLocalDateTime(),
            end: initial.end.toLocalDateTime(),
          ),
  );
  return range == null
      ? null
      : (start: CalendarDate.of(range.start), end: CalendarDate.of(range.end));
}

Future<T?> _pick<T>(BuildContext context, String title, List<Widget> rows) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: Space.m),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.m,
                  0,
                  Space.m,
                  Space.s,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              ...rows,
            ],
          ),
        ),
      ),
    );

/// Returns the ID of the chosen account.
Future<String?> pickAccount(
  BuildContext context,
  Iterable<Account> accounts, {
  required String title,
}) => _pick(context, title, [
  for (final a in accounts)
    ListTile(
      leading: IconBadge(icon: a.icon, color: a.color),
      title: Text(a.name),
      trailing: Text(a.currency.code),
      onTap: () => Navigator.pop(context, a.id),
    ),
]);

/// Returns the ID of the chosen category. Subcategories are indented.
Future<String?> pickCategory(
  BuildContext context,
  Iterable<Category> categories,
  CategoryKind kind, {
  bool Function(Category)? where,
}) {
  final active = [
    for (final c in categories)
      if (!c.deleted && c.kind == kind) c,
  ];
  Widget row(Category c) => ListTile(
    contentPadding: EdgeInsetsDirectional.only(
      start: c.parentId == null ? Space.m : Space.xl + Space.m,
      end: Space.m,
    ),
    leading: IconBadge(icon: c.icon, color: c.color),
    title: Text(c.name),
    enabled: where?.call(c) ?? true,
    onTap: () => Navigator.pop(context, c.id),
  );
  return _pick(context, context.l10n.category, [
    for (final parent in active)
      if (parent.parentId == null) ...[
        row(parent),
        for (final child in active)
          if (child.parentId == parent.id) row(child),
      ],
  ]);
}
