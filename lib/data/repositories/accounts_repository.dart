import 'package:drift/drift.dart';

import '../../domain/calendar_date.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../records.dart';
import 'repository.dart';

typedef AccountBalance = ({Account account, Money balance});

/// What happens to an account's transactions when it is deleted.
sealed class AccountDeletion {
  const AccountDeletion();
}

final class DeleteTransactions extends AccountDeletion {
  const DeleteTransactions();
}

final class MoveTransactions extends AccountDeletion {
  const MoveTransactions(this.toAccountId);
  final String toAccountId;
}

final class AccountsRepository extends Repository {
  AccountsRepository(super.store, {required super.clock, required super.newId});

  /// Accounts with their balance, archived ones included.
  Stream<List<AccountBalance>> watchAll() =>
      watch([db.accounts, db.transactions], all);

  Future<List<AccountBalance>> all() async {
    final accounts =
        await (db.select(db.accounts)
              ..where((a) => a.deleted.not())
              ..orderBy([
                (a) => OrderingTerm(expression: a.sortOrder),
                (a) => OrderingTerm(expression: a.id),
              ]))
            .get();
    return [
      for (final row in accounts)
        (
          account: accountFromRow(row),
          balance: Money(
            checkedAdd(row.openingMinor, await _history(row.id)),
            accountFromRow(row).currency,
          ),
        ),
    ];
  }

  /// Names of deleted accounts are needed for transactions that arrive from
  /// another device after the account was deleted.
  Stream<Map<String, Account>> watchNames() => watch([db.accounts], () async {
    final rows = await db.select(db.accounts).get();
    return {for (final r in rows) r.id: accountFromRow(r)};
  });

  /// Balance is always derived from history and never stored.
  Future<int> _history(String accountId) async {
    final row = await db
        .customSelect(
          'SELECT '
          '(SELECT COALESCE(SUM(minor), 0) FROM transactions '
          ' WHERE account_id = ?1 AND deleted = 0) AS own, '
          '(SELECT COALESCE(SUM(to_minor), 0) FROM transactions '
          ' WHERE to_account_id = ?1 AND to_account_id IS NOT NULL '
          ' AND deleted = 0) AS received',
          variables: [Variable(accountId)],
        )
        .getSingle();
    return checkedAdd(row.read<int>('own'), row.read<int>('received'));
  }

  Future<int> transactionCount(String accountId) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS n FROM transactions '
          'WHERE deleted = 0 AND (account_id = ?1 OR to_account_id = ?1)',
          variables: [Variable(accountId)],
        )
        .getSingle();
    return row.read<int>('n');
  }

  Future<Result<Account>> save(Account account) => write(() async {
    final name = account.name.trim();
    if (name.isEmpty || name.length > maxNameLength) {
      throw const Abort(InvalidName());
    }
    if (account.openingMinor.abs() > maxAmountMinor) {
      throw const Abort(TotalTooLarge());
    }
    final existing = await _find(account.id);
    if (existing != null && existing.currency != account.currency) {
      final count = await _referenceCount(account.id);
      if (count > 0) throw Abort(CurrencyLocked(count));
    }
    final saved = _copy(account, name: name);
    await store.put(saved);
    return saved;
  });

  /// Counts recurring rules too: their amounts are in the account's currency.
  Future<int> _referenceCount(String accountId) async {
    final rules = await _rulesUsing(accountId);
    return await transactionCount(accountId) + rules.length;
  }

  Future<List<RecurringRule>> _rulesUsing(String accountId) async => [
    for (final record in await store.list(RecordType.rule))
      if (record case (value: final RecurringRule rule, deleted: false))
        if (rule.template.accountId == accountId ||
            rule.template.toAccountId == accountId)
          rule,
  ];

  Future<Account?> _find(String id) async =>
      (await store.get(RecordType.account, id))?.value as Account?;

  Future<Result<void>> reorder(List<String> ids) => write(() async {
    for (final (i, id) in ids.indexed) {
      final account = await _find(id);
      if (account != null && account.sortOrder != i) {
        await store.put(_copy(account, sortOrder: i));
      }
    }
  });

  Future<Result<void>> setArchived(String id, {required bool archived}) =>
      write(() async {
        final account = await _find(id) ?? (throw const Abort(NotFound()));
        await store.put(_copy(account, archived: archived));
      });

  /// Records the difference as a visible transaction, or nothing when the
  /// balance is already right.
  Future<Result<void>> adjustBalance(String id, int targetMinor) =>
      write(() async {
        final account = await _find(id) ?? (throw const Abort(NotFound()));
        final current = checkedAdd(account.openingMinor, await _history(id));
        final difference = checkedAdd(targetMinor, -current);
        if (difference == 0) return;
        if (difference.abs() > maxAmountMinor) {
          throw const Abort(TotalTooLarge());
        }
        await store.put(
          Transaction(
            id: newId(),
            kind: TransactionKind.adjustment,
            date: today,
            accountId: id,
            minor: difference,
            createdAt: clock().millisecondsSinceEpoch,
          ),
        );
      });

  Future<Result<void>> delete(String id, AccountDeletion choice) =>
      write(() async {
        final account = await _find(id) ?? (throw const Abort(NotFound()));
        final target = switch (choice) {
          DeleteTransactions() => null,
          MoveTransactions(:final toAccountId) =>
            await _find(toAccountId) ?? (throw const Abort(NotFound())),
        };
        if (target != null && target.currency != account.currency) {
          throw const Abort(DifferentCurrencies());
        }
        final rows =
            await (db.select(db.transactions)..where(
                  (t) =>
                      t.deleted.not() &
                      (t.accountId.equals(id) | t.toAccountId.equals(id)),
                ))
                .get();
        for (final t in await store.assemble(rows)) {
          if (target == null) {
            await _deleteFrom(id, t);
          } else {
            await _moveTo(id, target.id, t);
          }
        }
        for (final rule in await _rulesUsing(id)) {
          final moved = target == null ? null : _moveRule(rule, id, target.id);
          await store.put(moved ?? rule, deleted: moved == null);
        }
        if (target != null) {
          final opening = checkedAdd(target.openingMinor, account.openingMinor);
          if (opening.abs() > maxAmountMinor) {
            throw const Abort(TotalTooLarge());
          }
          await store.put(_copy(target, openingMinor: opening));
        }
        await store.put(account, deleted: true);
      });

  /// The rule for another account, or null for a transfer between the two.
  static RecurringRule? _moveRule(RecurringRule rule, String from, String to) {
    final t = _moved(rule.template, from, to);
    if (t.accountId == t.toAccountId) return null;
    return RecurringRule(
      id: rule.id,
      schedule: rule.schedule,
      template: t,
      automatic: rule.automatic,
      activeFrom: rule.activeFrom,
    );
  }

  /// The other side of a transfer becomes an adjustment, so deleting one
  /// account never changes the balance of another.
  Future<void> _deleteFrom(String id, Transaction t) async {
    await store.put(t, deleted: true);
    if (t.kind != TransactionKind.transfer) return;
    final sent = t.toAccountId == id;
    await store.put(
      Transaction(
        id: newId(),
        kind: TransactionKind.adjustment,
        date: t.date,
        accountId: sent ? t.accountId : t.toAccountId!,
        minor: sent ? t.minor : t.toMinor!,
        payee: t.payee,
        note: t.note,
        tags: t.tags,
        createdAt: t.createdAt,
      ),
    );
  }

  Future<void> _moveTo(String from, String to, Transaction t) async {
    final moved = _moved(t, from, to);
    if (moved.accountId == moved.toAccountId) {
      // A transfer between the two accounts is now internal. Both sides are in
      // one currency, but a difference, such as a fee, must not disappear.
      await store.put(t, deleted: true);
      final rest = t.minor + t.toMinor!;
      if (rest == 0) return;
      await store.put(
        Transaction(
          id: newId(),
          kind: TransactionKind.adjustment,
          date: t.date,
          accountId: to,
          minor: rest,
          payee: t.payee,
          note: t.note,
          tags: t.tags,
          createdAt: t.createdAt,
        ),
      );
      return;
    }
    await store.put(moved);
  }

  /// What each day changed on one account, oldest first. Adding up in the
  /// database keeps years of entries from crossing the isolate border.
  Future<List<({CalendarDate date, int minor})>> changes(String id) async {
    final rows = await db
        .customSelect(
          'SELECT date, SUM(minor) AS minor FROM ('
          'SELECT date, minor FROM transactions '
          'WHERE account_id = ?1 AND deleted = 0 '
          'UNION ALL '
          'SELECT date, to_minor FROM transactions '
          'WHERE to_account_id = ?1 AND to_account_id IS NOT NULL '
          'AND deleted = 0) GROUP BY date ORDER BY date',
          variables: [Variable(id)],
        )
        .get();
    return [
      for (final row in rows)
        (
          date: CalendarDate.parse(row.read<String>('date')),
          minor: row.read<int>('minor'),
        ),
    ];
  }
}

Transaction _moved(Transaction t, String from, String to) => Transaction(
  id: t.id,
  kind: t.kind,
  date: t.date,
  accountId: t.accountId == from ? to : t.accountId,
  minor: t.minor,
  toAccountId: t.toAccountId == from ? to : t.toAccountId,
  toMinor: t.toMinor,
  splits: t.splits,
  payee: t.payee,
  note: t.note,
  tags: t.tags,
  ruleId: t.ruleId,
  createdAt: t.createdAt,
);

Account _copy(
  Account a, {
  String? name,
  int? sortOrder,
  bool? archived,
  int? openingMinor,
}) => Account(
  id: a.id,
  name: name ?? a.name,
  type: a.type,
  currency: a.currency,
  openingMinor: openingMinor ?? a.openingMinor,
  icon: a.icon,
  color: a.color,
  sortOrder: sortOrder ?? a.sortOrder,
  archived: archived ?? a.archived,
);
