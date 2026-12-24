import 'dart:convert';
import 'dart:math';

import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';

typedef Stored = ({int revision, bool deleted, Json data});

/// The rules of `sync_push` and `sync_pull` in Dart, for one user. The SQL has
/// its own tests; both follow docs/SYNC.md.
final class FakeSyncServer implements SyncServer {
  final records = <(String, String), Stored>{};
  final _answers = <String, Json>{};
  int revision = 0;
  int schemaVersion = 1;

  /// Versions that lost, by record. Every one must reach a conflict log.
  final lost = <(String, String, String)>[];

  /// Every version that was ever stored.
  final history = <String>{};

  static String version(String type, String id, bool deleted, Json data) =>
      '$type/$id $deleted ${jsonEncode(data)}';

  Json _copy(Object? json) => jsonDecode(jsonEncode(json)) as Json;

  @override
  Future<List<Json>> push(int schema, List<Json> operations) async {
    _checkSchema(schema);
    return [for (final op in operations) _copy(_apply(_copy(op)))];
  }

  void _checkSchema(int schema) {
    if (schema < schemaVersion) {
      throw const SyncException(SyncProblem.updateApp);
    }
  }

  Json _apply(Json op) {
    final opId = op['opId']! as String;
    if (_answers[opId] case final answer?) return answer;
    final key = (op['type']! as String, op['id']! as String);
    final data = op['data']! as Json;
    final value = recordFromJson(
      RecordType.values.byName(key.$1),
      key.$2,
      data,
    );
    for (final parent in parentsOf(value)) {
      if (!records.containsKey(parent)) {
        return {
          'opId': opId,
          'status': 'invalid',
          'reason': 'missing_reference',
        };
      }
    }
    final current = records[key];
    final deleted = op['deleted']! as bool;
    final unseen = current != null && current.revision > (op['base']! as int);
    final Json answer;
    if (current != null && op['create'] == true) {
      answer = _state(opId, 'exists', current);
    } else if (current != null && current.deleted && !deleted && unseen) {
      answer = _state(opId, 'deleted', current);
      lost.add((key.$1, key.$2, ''));
    } else {
      records[key] = (revision: ++revision, deleted: deleted, data: data);
      history.add(version(key.$1, key.$2, deleted, data));
      final overwritten =
          unseen &&
          !current.deleted &&
          (deleted || jsonEncode(current.data) != jsonEncode(data));
      if (overwritten) lost.add((key.$1, key.$2, jsonEncode(current.data)));
      answer = {
        'opId': opId,
        'status': 'applied',
        'revision': revision,
        if (overwritten) 'overwritten': current.data,
      };
    }
    return _answers[opId] = answer;
  }

  static Json _state(String opId, String status, Stored s) => {
    'opId': opId,
    'status': status,
    'revision': s.revision,
    'deleted': s.deleted,
    'data': s.data,
  };

  @override
  Future<({List<RemoteRecord> records, bool more})> pull(
    int schema,
    int after, {
    required int limit,
  }) async {
    _checkSchema(schema);
    final all = [
      for (final MapEntry(:key, :value) in records.entries)
        if (value.revision > after)
          (
            type: key.$1,
            id: key.$2,
            revision: value.revision,
            deleted: value.deleted,
            data: _copy(value.data),
          ),
    ]..sort((a, b) => a.revision.compareTo(b.revision));
    return (records: all.take(limit).toList(), more: all.length > limit);
  }
}

/// All records that [value] refers to.
Set<(String, String)> parentsOf(Object value) {
  final found = <(String, String)>{};
  void visit(Object? json) {
    switch (json) {
      case final Json map:
        for (final MapEntry(:key, :value) in map.entries) {
          final type = switch (key) {
            'accountId' || 'toAccountId' => 'account',
            'categoryId' || 'parentId' => 'category',
            'ruleId' => 'rule',
            _ => null,
          };
          if (type != null && value is String) found.add((type, value));
          visit(value);
        }
      case final List<Object?> list:
        list.forEach(visit);
    }
  }

  visit(recordToJson(value));
  return found;
}

/// A bad connection: requests and answers get lost, and old requests arrive
/// again later.
final class UnreliableServer implements SyncServer {
  UnreliableServer(this.inner, this.random);

  final FakeSyncServer inner;
  final Random random;

  /// Turned off for the final rounds, when everybody is online again.
  bool broken = true;
  final _delayed = <(int, List<Json>)>[];

  /// What the user does while a request is on its way.
  Future<void> Function()? meanwhile;

  static const _offline = SyncException(SyncProblem.offline);

  Future<void> _deliverOld() async {
    if (broken && _delayed.isNotEmpty && random.nextInt(3) == 0) {
      final (schema, ops) = _delayed.removeAt(random.nextInt(_delayed.length));
      await inner.push(schema, ops);
    }
  }

  @override
  Future<List<Json>> push(int schema, List<Json> operations) async {
    try {
      return await _push(schema, operations);
    } finally {
      if (broken) await meanwhile?.call();
    }
  }

  Future<List<Json>> _push(int schema, List<Json> operations) async {
    await _deliverOld();
    if (!broken) return inner.push(schema, operations);
    switch (random.nextInt(6)) {
      case 0:
        throw _offline;
      case 1:
        await inner.push(schema, operations);
        throw _offline;
      case 2:
        // The request arrives late, long after the client gave up.
        _delayed.add((schema, operations));
        throw _offline;
      case 3:
        await inner.push(schema, operations);
        return inner.push(schema, operations);
      default:
        return inner.push(schema, operations);
    }
  }

  @override
  Future<({List<RemoteRecord> records, bool more})> pull(
    int schema,
    int after, {
    required int limit,
  }) async {
    await _deliverOld();
    if (broken && random.nextInt(5) == 0) throw _offline;
    // Small pages make children arrive before their parents.
    final page = await inner.pull(
      schema,
      after,
      limit: broken ? 1 + random.nextInt(4) : limit,
    );
    if (broken) await meanwhile?.call();
    return page;
  }
}
