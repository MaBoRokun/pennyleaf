import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/failure.dart';
import '../records.dart';
import 'repository.dart';

/// A version that lost against another device.
final class Conflict {
  const Conflict({
    required this.id,
    required this.type,
    required this.value,
    required this.byDeletion,
    required this.at,
  });

  final int id;
  final RecordType type;

  /// The lost version as a domain object.
  final Object value;
  final bool byDeletion;
  final DateTime at;
}

typedef SyncCounts = ({int waiting, int refused, DateTime? lastSuccess});

/// What the sync screens show.
final class SyncRepository extends Repository {
  SyncRepository(super.store, {required super.clock, required super.newId});

  Stream<SyncCounts> watchCounts() => watch([db.outbox, db.syncValues], counts);

  Future<SyncCounts> counts() async {
    final entries = await db.select(db.outbox).get();
    final last = await (db.select(
      db.syncValues,
    )..where((v) => v.key.equals('lastSuccess'))).getSingleOrNull();
    return (
      waiting: entries.length,
      refused: entries.where((e) => e.problem != null).length,
      lastSuccess: last == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(last.value),
    );
  }

  Stream<List<Conflict>> watchConflicts() => watch([db.conflicts], conflicts);

  Future<List<Conflict>> conflicts() async {
    final rows = await (db.select(
      db.conflicts,
    )..orderBy([(c) => OrderingTerm.desc(c.id)])).get();
    return [
      for (final r in rows)
        Conflict(
          id: r.id,
          type: RecordType.values.byName(r.type),
          value: recordFromJson(
            RecordType.values.byName(r.type),
            r.recordId,
            jsonDecode(r.data) as Json,
          ),
          byDeletion: r.byDeletion,
          at: DateTime.fromMillisecondsSinceEpoch(r.createdAt),
        ),
    ];
  }

  /// Makes the lost version the current one again, on all devices.
  Future<Result<void>> restore(Conflict conflict) => write(() async {
    await store.put(conflict.value);
    await _remove(conflict);
  });

  Future<Result<void>> dismiss(Conflict conflict) =>
      write(() => _remove(conflict));

  Future<void> _remove(Conflict conflict) =>
      (db.delete(db.conflicts)..where((c) => c.id.equals(conflict.id))).go();

  /// Copies the records of another database into this one, on first sign-in.
  /// Records that exist here already stay as they are.
  Future<Result<int>> copyFrom(RecordStore other) => write(() async {
    var copied = 0;
    for (final type in RecordType.values) {
      final existing = {
        for (final r in await store.list(type)) recordId(r.value),
      };
      for (final r in await other.list(type)) {
        if (existing.contains(recordId(r.value))) continue;
        await store.put(r.value, deleted: r.deleted);
        copied++;
      }
    }
    return copied;
  });
}
