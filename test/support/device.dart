import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sync/sync_engine.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';

import 'world.dart';

/// One phone with its own database and its own connection to the server.
final class Device {
  Device(String name, SyncServer server)
    : server = Connection(server),
      w = World(operationPrefix: name) {
    restart();
  }

  final World w;
  final Connection server;
  late SyncEngine engine;

  void restart() => engine = SyncEngine(w.store, server, clock: w.clock);

  Future<void> sync() => engine.run();

  /// Every record of this device, comparable with another device.
  Future<Map<String, String>> contents() async => {
    for (final type in RecordType.values)
      for (final r in await w.store.list(type))
        '${type.name}/${recordId(r.value)}':
            '${r.deleted} ${recordToJson(r.value)}',
  };
}

/// Lets a test break one thing at a time.
final class Connection implements SyncServer {
  Connection(this.inner);

  final SyncServer inner;
  bool loseNextAnswer = false;
  String? refuse;
  int? pageSize;
  List<Json>? lastPush;

  @override
  Future<List<Json>> push(int schema, List<Json> operations) async {
    lastPush = operations;
    if (refuse case final reason?) {
      return [
        for (final op in operations)
          {'opId': op['opId'], 'status': 'invalid', 'reason': reason},
      ];
    }
    final answer = await inner.push(schema, operations);
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const SyncException(SyncProblem.offline);
    }
    return answer;
  }

  @override
  Future<({List<RemoteRecord> records, bool more})> pull(
    int schema,
    int after, {
    required int limit,
  }) => inner.pull(schema, after, limit: pageSize ?? limit);
}
