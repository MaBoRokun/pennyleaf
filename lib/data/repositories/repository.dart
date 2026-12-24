import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:sqlite3/common.dart';

import '../../domain/calendar_date.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../database.dart';
import '../records.dart';

typedef Clock = DateTime Function();
typedef IdGenerator = String Function();

/// Thrown inside [Repository.write] to roll back and return a typed failure.
final class Abort implements Exception {
  const Abort(this.failure);
  final AppFailure failure;
}

abstract base class Repository {
  Repository(this.store, {required this.clock, required this.newId});

  final RecordStore store;
  final Clock clock;
  final IdGenerator newId;

  AppDatabase get db => store.db;

  CalendarDate get today => CalendarDate.of(clock());

  /// Runs one unit of work in a single database transaction. Either all of it
  /// is saved or none of it.
  Future<Result<T>> write<T>(Future<T> Function() work) async {
    try {
      return Ok(await db.transaction(work));
    } on Object catch (error) {
      return Err(failureFrom(error));
    }
  }

  /// Emits the result of [read] now and again after any change to [tables].
  /// Changes during a read cause one more read, so the last value is current.
  Stream<T> watch<T>(
    List<ResultSetImplementation<dynamic, dynamic>> tables,
    Future<T> Function() read,
  ) {
    late final StreamController<T> controller;
    StreamSubscription<Object?>? updates;
    var reading = false;
    var changed = false;

    Future<void> refresh() async {
      changed = true;
      if (reading) return;
      reading = true;
      while (changed && !controller.isClosed) {
        changed = false;
        try {
          final value = await read();
          if (!controller.isClosed) controller.add(value);
        } on Object catch (error, stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        }
      }
      reading = false;
    }

    controller = StreamController<T>(
      onListen: () {
        updates = db
            .tableUpdates(TableUpdateQuery.onAllTables(tables))
            .listen((_) => refresh());
        unawaited(refresh());
      },
      onCancel: () async {
        await updates?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }
}

/// Maps an error to something the UI can explain. The original error is not
/// logged here, because it may contain amounts or names.
AppFailure failureFrom(Object error) => switch (error) {
  Abort(:final failure) => failure,
  MoneyOverflow() => const TotalTooLarge(),
  // SQLITE_FULL. Drift wraps errors that cross from the database isolate.
  SqliteException(resultCode: 13) => const StorageFull(),
  DriftRemoteException(:final remoteCause) => failureFrom(remoteCause),
  CouldNotRollBackException(:final cause) => failureFrom(cause),
  _ => const UnexpectedFailure(),
};
