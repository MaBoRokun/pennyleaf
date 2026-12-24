import 'package:drift/drift.dart';

import '../../domain/budget.dart';
import '../../domain/calendar_date.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../records.dart';
import 'repository.dart';

final class CategoriesRepository extends Repository {
  CategoriesRepository(
    super.store, {
    required super.clock,
    required super.newId,
  });

  /// All categories, deleted ones included so that old names still resolve.
  Stream<List<Category>> watchAll() => watch([db.categories], () async {
    final rows =
        await (db.select(db.categories)..orderBy([
              (c) => OrderingTerm(expression: c.sortOrder),
              (c) => OrderingTerm(expression: c.id),
            ]))
            .get();
    return [for (final r in rows) categoryFromRow(r)];
  });

  Future<Result<Category>> save(Category category) => write(() async {
    final name = category.name.trim();
    if (name.isEmpty || name.length > maxNameLength) {
      throw const Abort(InvalidName());
    }
    final existing = await _find(category.id);
    final children = await _children(category.id);
    if (category.parentId case final parentId?) {
      final parent = await _find(parentId);
      final valid =
          parent != null &&
          !parent.deleted &&
          parent.parentId == null &&
          parent.kind == category.kind &&
          parentId != category.id &&
          children.isEmpty;
      if (!valid) throw const Abort(InvalidCategoryLevel());
    }
    // Moving between income and spending would rewrite old reports.
    if (existing != null && existing.kind != category.kind) {
      throw const Abort(InvalidCategoryLevel());
    }
    final saved = _copy(category, name: name, parentId: category.parentId);
    await store.put(saved);
    return saved;
  });

  Future<Category?> _find(String id) async =>
      (await store.get(RecordType.category, id))?.value as Category?;

  Future<List<Category>> _children(String id) async {
    final rows = await (db.select(
      db.categories,
    )..where((c) => c.parentId.equals(id) & c.deleted.not())).get();
    return [for (final r in rows) categoryFromRow(r)];
  }

  Future<int> transactionCount(String id) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(DISTINCT t.id) AS n FROM transaction_splits s '
          'JOIN transactions t ON t.id = s.transaction_id '
          'WHERE s.category_id = ? AND t.deleted = 0',
          variables: [Variable(id)],
        )
        .getSingle();
    return row.read<int>('n');
  }

  /// Deletes a category that nothing uses. Otherwise it has to be merged.
  Future<Result<void>> delete(String id) => write(() async {
    final category = await _find(id) ?? (throw const Abort(NotFound()));
    final count = await transactionCount(id);
    final inRules = (await _rulesUsing(id)).length;
    if (count + inRules > 0) throw Abort(CategoryInUse(count + inRules));
    if ((await _children(id)).isNotEmpty) {
      throw const Abort(InvalidCategoryLevel());
    }
    for (final budget in await store.budgets()) {
      if (budget.categoryId == id) await store.put(budget, deleted: true);
    }
    await store.put(category, deleted: true);
  });

  /// Moves transactions, rules, subcategories and budgets from one category to
  /// another, then deletes the first.
  Future<Result<void>> merge(String fromId, String toId) => write(() async {
    final from = await _find(fromId) ?? (throw const Abort(NotFound()));
    final to = await _find(toId) ?? (throw const Abort(NotFound()));
    if (fromId == toId || from.kind != to.kind || to.deleted) {
      throw const Abort(InvalidCategoryLevel());
    }

    // Deleted transactions move as well, so that undo restores a valid one.
    final rows = await db
        .customSelect(
          'SELECT DISTINCT t.* FROM transactions t '
          'JOIN transaction_splits s ON s.transaction_id = t.id '
          'WHERE s.category_id = ?',
          variables: [Variable(fromId)],
        )
        .get();
    final transactions = [for (final r in rows) db.transactions.map(r.data)];
    for (final (i, t) in (await store.assemble(transactions)).indexed) {
      await store.put(
        _withCategory(t, fromId, toId),
        deleted: transactions[i].deleted,
      );
    }
    for (final rule in await _rulesUsing(fromId)) {
      await store.put(
        RecurringRule(
          id: rule.id,
          schedule: rule.schedule,
          automatic: rule.automatic,
          activeFrom: rule.activeFrom,
          template: _withCategory(rule.template, fromId, toId),
        ),
      );
    }

    // Merging into a subcategory must not create a third level.
    final newParent = to.parentId ?? to.id;
    if (to.parentId == fromId) {
      await store.put(_copy(to, parentId: null));
    }
    for (final child in await _children(fromId)) {
      if (child.id == toId) continue;
      final parent = to.parentId == fromId ? to.id : newParent;
      await store.put(_copy(child, parentId: parent));
    }
    await _mergeBudgets(fromId, toId);
    await store.put(from, deleted: true);
  });

  Future<void> _mergeBudgets(String fromId, String toId) async {
    final budgets = await store.budgets();
    final source = budgets.where((b) => b.categoryId == fromId).firstOrNull;
    final target = budgets.where((b) => b.categoryId == toId).firstOrNull;
    if (source == null) return;
    if (target == null) {
      await store.put(
        Budget(
          id: source.id,
          categoryId: toId,
          currencyCode: source.currencyCode,
          rollover: source.rollover,
          limits: source.limits,
        ),
      );
      return;
    }
    if (source.currencyCode != target.currencyCode) {
      throw const Abort(DifferentCurrencies());
    }
    final dates = {
      for (final l in [...source.limits, ...target.limits]) l.from,
    }.toList()..sort();
    int at(Budget b, CalendarDate date) =>
        b.limitIn((start: date, end: date)) ?? 0;
    await store.put(
      Budget(
        id: target.id,
        categoryId: toId,
        currencyCode: target.currencyCode,
        rollover: target.rollover,
        limits: [
          for (final date in dates)
            (from: date, minor: checkedAdd(at(source, date), at(target, date))),
        ],
      ),
    );
    await store.put(source, deleted: true);
  }

  Future<List<RecurringRule>> _rulesUsing(String categoryId) async => [
    for (final record in await store.list(RecordType.rule))
      if (record case (value: final RecurringRule rule, deleted: false))
        if (rule.template.splits.any((s) => s.categoryId == categoryId)) rule,
  ];
}

Transaction _withCategory(Transaction t, String from, String to) => Transaction(
  id: t.id,
  kind: t.kind,
  date: t.date,
  accountId: t.accountId,
  minor: t.minor,
  toAccountId: t.toAccountId,
  toMinor: t.toMinor,
  splits: [
    for (final s in t.splits)
      s.categoryId == from ? (categoryId: to, minor: s.minor) : s,
  ],
  payee: t.payee,
  note: t.note,
  tags: t.tags,
  ruleId: t.ruleId,
  createdAt: t.createdAt,
);

Category _copy(Category c, {required String? parentId, String? name}) =>
    Category(
      id: c.id,
      name: name ?? c.name,
      kind: c.kind,
      parentId: parentId,
      icon: c.icon,
      color: c.color,
      sortOrder: c.sortOrder,
    );
