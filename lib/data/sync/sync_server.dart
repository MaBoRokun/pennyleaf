import '../records.dart';

/// Why sync could not finish. Local data stays usable in every case.
enum SyncProblem {
  /// No connection, or the server did not answer. Tried again later.
  offline,

  /// The session ended. The user has to sign in again.
  signedOut,

  /// Another device wrote a newer data format.
  updateApp,

  /// The server has an older format than this app.
  updateServer,

  /// Anything else. Tried again later.
  failed,
}

final class SyncException implements Exception {
  const SyncException(this.problem);
  final SyncProblem problem;

  @override
  String toString() => 'SyncException(${problem.name})';
}

/// One record as the server stores it.
typedef RemoteRecord = ({
  String type,
  String id,
  int revision,
  bool deleted,
  Json data,
});

/// The two calls of the protocol. The simulation tests replace the server with
/// one that loses, repeats and delays messages.
abstract interface class SyncServer {
  /// Sends operations and returns one result for each, in the same order.
  Future<List<Json>> push(int schema, List<Json> operations);

  /// Records after a revision, in revision order.
  Future<({List<RemoteRecord> records, bool more})> pull(
    int schema,
    int after, {
    required int limit,
  });
}
