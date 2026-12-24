import 'background.dart';
import 'database.dart';
import 'records.dart';
import 'repositories/accounts_repository.dart';
import 'repositories/categories_repository.dart';
import 'repositories/files_repository.dart';
import 'repositories/planning_repository.dart';
import 'repositories/repository.dart';
import 'repositories/settings_repository.dart';
import 'repositories/sync_repository.dart';
import 'repositories/transactions_repository.dart';

/// All repositories over one open database.
final class Ledger {
  Ledger(
    AppDatabase db, {
    required Clock clock,
    required IdGenerator newId,
    Background background = runInBackground,
    bool syncs = false,
  }) : this._(
         RecordStore(db, newOperationId: syncs ? newId : null),
         clock,
         newId,
         background,
       );

  Ledger._(this.store, Clock clock, IdGenerator newId, Background background)
    : accounts = AccountsRepository(store, clock: clock, newId: newId),
      categories = CategoriesRepository(store, clock: clock, newId: newId),
      transactions = TransactionsRepository(store, clock: clock, newId: newId),
      settings = SettingsRepository(store, clock: clock, newId: newId),
      sync = SyncRepository(store, clock: clock, newId: newId) {
    planning = PlanningRepository(
      store,
      clock: clock,
      newId: newId,
      transactions: transactions,
    );
    files = FilesRepository(
      store,
      clock: clock,
      newId: newId,
      transactions: transactions,
      background: background,
    );
  }

  final RecordStore store;
  final AccountsRepository accounts;
  final CategoriesRepository categories;
  final TransactionsRepository transactions;
  final SettingsRepository settings;
  final SyncRepository sync;
  late final PlanningRepository planning;
  late final FilesRepository files;

  Future<void> close() => store.db.close();
}
