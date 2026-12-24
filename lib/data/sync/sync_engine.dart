import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/entities.dart' as domain;
import '../database.dart';
import '../records.dart';
import '../repositories/repository.dart';
import 'sync_server.dart';

/// Moves changes between one account database and the server. It only reads and
/// writes the database: screens never wait for it.
final class SyncEngine {
  SyncEngine(this.store, this.server, {required this.clock});

  /// Format of the records. Raise it together with `private.schema_version()`
  /// on the server when old apps could not read new data.
  static const schema = 1;
  static const _batch = 200;
  static const _cursor = 'cursor';
  static const _lastSuccess = 'lastSuccess';

  final RecordStore store;
  final SyncServer server;
  final Clock clock;

  bool _stopped = false;
  Future<void>? _running;

  AppDatabase get _db => store.db;

  /// Pushes, then pulls. Calls during a run share that run. Throws a
  /// [SyncException].
  Future<void> run() => _running ??= _run().whenComplete(() => _running = null);

  Future<void> _run() async {
    await _push();
    await _pull();
    await _setValue(_lastSuccess, clock().millisecondsSinceEpoch);
  }

  /// Ends the current run at the next safe point. Afterwards the database can
  /// be closed; whatever was not confirmed is sent again next time.
  Future<void> stop() async {
    _stopped = true;
    try {
      await _running;
    } on SyncException {
      // The run was given up on purpose.
    }
  }

  void _checkStopped() {
    if (_stopped) throw const SyncException(SyncProblem.failed);
  }

  // Push

  Future<void> _push() async {
    // Refused entries wait for the next run, or this would never end.
    final refused = <int>{};
    while (true) {
      _checkStopped();
      final batch = await _db.transaction(() => _nextBatch(refused));
      if (batch.isEmpty) return;
      final results = await server.push(schema, [
        for (final entry in batch) jsonDecode(entry.sentPayload!) as Json,
      ]);
      if (results.length != batch.length) {
        throw const SyncException(SyncProblem.failed);
      }
      await _db.transaction(() async {
        for (final (i, entry) in batch.indexed) {
          final accepted = await _applyResult(entry, results[i]);
          if (!accepted) refused.add(entry.seq);
        }
      });
    }
  }

  /// The oldest entry of each record, parents first. An entry is frozen here:
  /// from now on it is only repeated, and later edits get their own entry.
  Future<List<OutboxRow>> _nextBatch(Set<int> refused) async {
    final rows =
        await (_db.select(_db.outbox)
              ..where(
                (o) =>
                    o.seq.isNotIn(refused) &
                    o.seq.isInQuery(
                      _db.selectOnly(_db.outbox)
                        ..addColumns([_db.outbox.seq.min()])
                        ..groupBy([_db.outbox.type, _db.outbox.recordId]),
                    ),
              )
              ..orderBy([
                (o) => OrderingTerm(expression: o.priority),
                (o) => OrderingTerm(expression: o.seq),
              ])
              ..limit(_batch))
            .get();
    final batch = <OutboxRow>[];
    for (final row in rows) {
      if (row.sentPayload != null) {
        batch.add(row);
        continue;
      }
      final type = RecordType.values.byName(row.type);
      final record = (await store.get(type, row.recordId))!;
      final payload = jsonEncode({
        'opId': row.operationId,
        'type': row.type,
        'id': row.recordId,
        'base': await _revision(row.type, row.recordId),
        'create': row.generated,
        'deleted': record.deleted,
        'data': recordToJson(record.value),
      });
      await _updateEntry(row.seq, OutboxCompanion(sentPayload: Value(payload)));
      batch.add(row.copyWith(sentPayload: Value(payload)));
    }
    return batch;
  }

  /// Returns false when the server refused the entry, which then stays.
  Future<bool> _applyResult(OutboxRow entry, Json result) async {
    final type = RecordType.values.byName(entry.type);
    if (result['opId'] != entry.operationId) {
      throw const SyncException(SyncProblem.failed);
    }
    if (result['status'] == 'invalid') {
      // Read again next time: the user may have corrected it by then. The new
      // attempt needs a new ID, because a late copy of this one could still
      // reach the server and use up the old ID with the old content.
      await _updateEntry(
        entry.seq,
        OutboxCompanion(
          operationId: Value(store.newOperationId!()),
          sentPayload: const Value(null),
          problem: Value(result['reason'] as String? ?? 'unknown'),
        ),
      );
      await _mergeUnsent(entry);
      return false;
    }
    await (_db.delete(_db.outbox)..where((o) => o.seq.equals(entry.seq))).go();
    final revision = result['revision']! as int;
    switch (result['status']) {
      case 'applied':
        await _setRevision(entry.type, entry.recordId, revision);
        if (result['overwritten'] case final Json lost) {
          await _log(entry.type, entry.recordId, lost, byDeletion: false);
        }
      case 'deleted':
        // The deletion wins, also over edits made since this one was sent.
        final mine = await store.get(type, entry.recordId);
        final sent = jsonDecode(entry.sentPayload!) as Json;
        await _log(
          entry.type,
          entry.recordId,
          mine == null || mine.deleted
              ? sent['data']! as Json
              : recordToJson(mine.value),
          byDeletion: true,
        );
        await _dropEntries(entry.type, entry.recordId);
        await _accept(_remoteOf(entry, result));
      case 'exists':
        if (await _hasEntry(entry.type, entry.recordId)) {
          // Edited here meanwhile. That edit is sent next and will win.
          await _setRevision(entry.type, entry.recordId, revision);
          await _log(
            entry.type,
            entry.recordId,
            result['data']! as Json,
            byDeletion: false,
          );
        } else {
          await _accept(_remoteOf(entry, result));
        }
      default:
        throw const SyncException(SyncProblem.failed);
    }
    return true;
  }

  static RemoteRecord _remoteOf(OutboxRow entry, Json result) => (
    type: entry.type,
    id: entry.recordId,
    revision: result['revision']! as int,
    deleted: result['deleted']! as bool,
    data: result['data']! as Json,
  );

  /// After a refusal the entry is unsent again. If the user edited the record
  /// meanwhile there is a newer unsent entry too, and the two become one.
  Future<void> _mergeUnsent(OutboxRow entry) async {
    final newer = _db.delete(_db.outbox)
      ..where(
        (o) =>
            o.type.equals(entry.type) &
            o.recordId.equals(entry.recordId) &
            o.seq.isBiggerThanValue(entry.seq),
      );
    if (await newer.go() > 0) {
      await _updateEntry(
        entry.seq,
        const OutboxCompanion(generated: Value(false)),
      );
    }
  }

  // Pull

  Future<void> _pull() async {
    var more = true;
    while (more) {
      _checkStopped();
      final page = await server.pull(
        schema,
        await _value(_cursor) ?? 0,
        limit: _batch,
      );
      await _db.transaction(() async {
        for (final record in page.records) {
          await _receive(record);
        }
        await _retryDeferred();
        if (page.records.isNotEmpty) {
          await _setValue(_cursor, page.records.last.revision);
        }
      });
      more = page.more;
    }
  }

  Future<void> _receive(RemoteRecord record) async {
    // An unconfirmed local change goes first. The server then reports the
    // version that lost, and it lands in the conflict log.
    if (await _hasEntry(record.type, record.id)) return;
    if (await _revision(record.type, record.id) >= record.revision) return;
    await _accept(record);
  }

  /// Writes the server's version, or keeps it aside until its parents exist.
  Future<void> _accept(RemoteRecord record) async {
    final type = RecordType.values.asNameMap()[record.type];
    if (type == null) throw const SyncException(SyncProblem.updateApp);
    final Object value;
    try {
      value = recordFromJson(type, record.id, record.data);
    } on FormatException {
      throw const SyncException(SyncProblem.updateApp);
    }
    if (await _missesParent(value)) {
      await _db
          .into(_db.syncDeferred)
          .insertOnConflictUpdate(
            SyncDeferredCompanion.insert(
              type: record.type,
              recordId: record.id,
              revision: record.revision,
              deleted: record.deleted,
              data: jsonEncode(record.data),
            ),
          );
      return;
    }
    await store.write(value, deleted: record.deleted);
    await _setRevision(record.type, record.id, record.revision);
    await _removeDeferred(record.type, record.id);
  }

  Future<void> _retryDeferred() async {
    var progress = true;
    while (progress) {
      progress = false;
      for (final row in await _db.select(_db.syncDeferred).get()) {
        await _receive((
          type: row.type,
          id: row.recordId,
          revision: row.revision,
          deleted: row.deleted,
          data: jsonDecode(row.data) as Json,
        ));
        if (await _revision(row.type, row.recordId) >= row.revision) {
          await _removeDeferred(row.type, row.recordId);
          progress = true;
        }
      }
    }
  }

  Future<void> _removeDeferred(String type, String id) => (_db.delete(
    _db.syncDeferred,
  )..where((d) => d.type.equals(type) & d.recordId.equals(id))).go();

  Future<bool> _missesParent(Object value) async {
    for (final (type, id) in _parents(value)) {
      if (await store.get(type, id) == null) return true;
    }
    return false;
  }

  static Set<(RecordType, String)> _parents(Object value) => switch (value) {
    domain.Category(:final parentId?) => {(RecordType.category, parentId)},
    domain.Transaction() => {
      (RecordType.account, value.accountId),
      if (value.toAccountId case final id?) (RecordType.account, id),
      if (value.ruleId case final id?) (RecordType.rule, id),
      for (final s in value.splits) (RecordType.category, s.categoryId),
    },
    _ => switch (recordToJson(value)['categoryId']) {
      final String id => {(RecordType.category, id)},
      _ => const {},
    },
  };

  // Small helpers

  Future<void> _updateEntry(int seq, OutboxCompanion values) =>
      (_db.update(_db.outbox)..where((o) => o.seq.equals(seq))).write(values);

  Future<void> _dropEntries(String type, String id) => (_db.delete(
    _db.outbox,
  )..where((o) => o.type.equals(type) & o.recordId.equals(id))).go();

  Future<bool> _hasEntry(String type, String id) async =>
      await (_db.select(_db.outbox)
            ..where((o) => o.type.equals(type) & o.recordId.equals(id))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  Future<int> _revision(String type, String id) async =>
      (await (_db.select(_db.syncRevisions)
                ..where((r) => r.type.equals(type) & r.recordId.equals(id)))
              .getSingleOrNull())
          ?.revision ??
      0;

  Future<void> _setRevision(String type, String id, int revision) => _db
      .into(_db.syncRevisions)
      .insertOnConflictUpdate(
        SyncRevisionsCompanion.insert(
          type: type,
          recordId: id,
          revision: revision,
        ),
      );

  Future<void> _log(
    String type,
    String id,
    Json data, {
    required bool byDeletion,
  }) => _db
      .into(_db.conflicts)
      .insert(
        ConflictsCompanion.insert(
          type: type,
          recordId: id,
          data: jsonEncode(data),
          byDeletion: byDeletion,
          createdAt: clock().millisecondsSinceEpoch,
        ),
      );

  Future<int?> _value(String key) async => (await (_db.select(
    _db.syncValues,
  )..where((v) => v.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setValue(String key, int value) => _db
      .into(_db.syncValues)
      .insertOnConflictUpdate(
        SyncValuesCompanion.insert(key: key, value: value),
      );
}
