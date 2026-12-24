import 'dart:math';

import 'package:pennyleaf/data/repositories/accounts_repository.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import 'world.dart';

/// One random action of a user. Some are refused, as they would be in the app.
Future<void> randomChange(World w, Random random, int step) async {
  final accounts = [for (final a in await w.accounts.all()) a.account.id];
  final entries = await w.transactions.list(const TransactionFilter());
  String anyAccount() => accounts[random.nextInt(accounts.length)];
  final amount = 1 + random.nextInt(5000);
  switch (random.nextInt(12)) {
    case 0 || 1 || 2 when accounts.isNotEmpty:
      await w.transactions.save(
        expense(
          't${random.nextInt(40)}',
          -amount,
          accountId: anyAccount(),
          category: ['food', 'cafes', 'home', 'c1'][random.nextInt(4)],
          payee: 'step $step',
        ),
      );
    case 3 when accounts.length > 1:
      final from = anyAccount();
      final to = anyAccount();
      await w.transactions.save(
        transfer('m${random.nextInt(9)}', from, to, amount),
      );
    case 4 || 5 when entries.isNotEmpty:
      await w.transactions.delete(entries[random.nextInt(entries.length)].id);
    case 6:
      await w.transactions.restore('t${random.nextInt(40)}');
    case 7:
      await w.accounts.save(
        account(['a', 'b', 'x', 'y'][random.nextInt(4)], name: 'step $step'),
      );
    case 8 when accounts.length > 1 && random.nextInt(4) == 0:
      final from = anyAccount();
      final to = anyAccount();
      await w.accounts.delete(
        from,
        random.nextBool() || from == to
            ? const DeleteTransactions()
            : MoveTransactions(to),
      );
    case 9:
      await w.categories.save(
        Category(
          id: 'c1',
          name: 'step $step',
          kind: CategoryKind.expense,
          parentId: random.nextBool() ? 'home' : null,
        ),
      );
    case 10 when accounts.isNotEmpty:
      await w.planning.saveRule(
        RecurringRule(
          id: 'r${random.nextInt(2)}',
          schedule: Schedule(
            frequency: Frequency.monthly,
            start: d('2025-12-31'),
          ),
          template: expense('', -amount, accountId: anyAccount()),
          automatic: true,
          activeFrom: d('2025-12-31'),
        ),
      );
    case 11:
      await w.planning.createDue();
  }
}
