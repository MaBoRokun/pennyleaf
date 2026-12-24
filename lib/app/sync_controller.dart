import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/preferences.dart';
import '../data/records.dart';
import '../data/sync/account_service.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_server.dart';
import '../domain/failure.dart';
import 'providers.dart';

/// Null when the app was built without a server. Sync then does not exist.
final accountServiceProvider = Provider<AccountService?>((_) => null);

final randomProvider = Provider<Random>((_) => Random());

@immutable
sealed class SyncStatus {
  const SyncStatus();
}

/// The open database belongs to this device only.
final class SyncOff extends SyncStatus {
  const SyncOff();
}

final class SyncIdle extends SyncStatus {
  const SyncIdle();
}

final class SyncRunning extends SyncStatus {
  const SyncRunning();
}

final class SyncFailed extends SyncStatus {
  const SyncFailed(this.problem);
  final SyncProblem problem;
}

final syncProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

final syncCountsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(ledgerProvider).sync.watchCounts(),
);

final conflictsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(ledgerProvider).sync.watchConflicts(),
);

/// Runs sync at the start, when the app comes back, a moment after changes,
/// and on request. There is no background service.
final class SyncController extends Notifier<SyncStatus> {
  static const changeDelay = Duration(seconds: 3);
  static const _firstRetry = Duration(seconds: 5);
  static const _longestRetry = Duration(minutes: 15);

  SyncEngine? _engine;

  /// Owner of the open database.
  String? _userId;
  Timer? _timer;
  Duration _planned = Duration.zero;
  int _failures = 0;

  @override
  SyncStatus build() {
    final service = ref.watch(accountServiceProvider);
    final session = ref.watch(sessionProvider).value;
    _engine = null;
    _failures = 0;
    if (service == null || session?.kind != SessionKind.account) {
      return const SyncOff();
    }
    _userId = session!.userId;
    final ledger = session.ledger;
    final engine = _engine = SyncEngine(
      ledger.store,
      service.server,
      clock: ref.watch(clockProvider),
    );
    // Entries that the server refused wait for an edit, not for a timer.
    final changes = ledger.sync
        .watchCounts()
        .map((c) => c.waiting - c.refused)
        .distinct()
        .listen((waiting) {
          if (waiting > 0 && state is SyncIdle) _schedule(changeDelay);
        });
    final lifecycle = AppLifecycleListener(
      onResume: () => _schedule(Duration.zero),
    );
    ref.onDispose(() {
      _timer?.cancel();
      unawaited(changes.cancel());
      lifecycle.dispose();
      unawaited(engine.stop());
    });
    _schedule(Duration.zero);
    return const SyncIdle();
  }

  /// Keeps a run that is already planned for sooner.
  void _schedule(Duration delay) {
    if ((_timer?.isActive ?? false) && _planned <= delay) return;
    _timer?.cancel();
    _planned = delay;
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  /// Runs now and returns the problem, if there was one.
  Future<SyncProblem?> syncNow() async {
    final engine = _engine;
    if (engine == null) return null;
    _timer?.cancel();
    // After a session ended, somebody else may sign in while this database is
    // still open. Its records must never reach another account.
    if (ref.read(accountServiceProvider)?.user?.id != _userId) {
      state = const SyncFailed(SyncProblem.signedOut);
      return SyncProblem.signedOut;
    }
    state = const SyncRunning();
    SyncProblem? problem;
    try {
      await engine.run();
    } on SyncException catch (e) {
      problem = e.problem;
    } on Object {
      problem = SyncProblem.failed;
    }
    if (!ref.mounted || engine != _engine) return problem;
    if (problem == null) {
      _failures = 0;
      state = const SyncIdle();
      final counts = await ref.read(ledgerProvider).sync.counts();
      if (!ref.mounted || engine != _engine) return problem;
      // Changes made during the run.
      if (counts.waiting > counts.refused) _schedule(changeDelay);
    } else {
      state = SyncFailed(problem);
      // The other problems need the user or an update, so repeating is useless.
      if (problem == SyncProblem.offline || problem == SyncProblem.failed) {
        _schedule(retryDelay(_failures++, ref.read(randomProvider)));
      }
    }
    return problem;
  }

  /// Doubles with every failure. The random part keeps many devices from
  /// coming back at the same moment.
  static Duration retryDelay(int failures, Random random) {
    final full = _firstRetry * pow(2, min(failures, 10)).toInt();
    final capped = full > _longestRetry ? _longestRetry : full;
    return capped * (0.5 + random.nextDouble() / 2);
  }

  // Changing accounts

  /// Shows the data of the signed-in user.
  Future<void> openAccount() async {
    final user = ref.read(accountServiceProvider)!.user!;
    await ref
        .read(sessionProvider.notifier)
        .switchTo(SessionKind.account, userId: user.id);
  }

  /// Copies what this device had before into the account. Fetches the account
  /// first, so that nothing newer is replaced, and copies nothing if that did
  /// not work. Both parts of the result are null after success.
  Future<({SyncProblem? problem, AppFailure? failure})> copyLocalData() async {
    // Without an engine nothing was fetched, so nothing may be copied.
    final problem = _engine == null ? SyncProblem.failed : await syncNow();
    if (problem != null) {
      return (problem: problem, failure: null);
    }
    final db = await ref
        .read(databaseOpenerProvider)
        .open(SessionController.databaseName(SessionKind.local, null));
    try {
      final result = await ref
          .read(ledgerProvider)
          .sync
          .copyFrom(RecordStore(db));
      return switch (result) {
        Ok() => (problem: null, failure: null),
        Err(:final failure) => (problem: null, failure: failure),
      };
    } finally {
      await db.close();
    }
  }

  /// Leaves the account. [keepData] decides about the copy on this device.
  Future<void> signOut({required bool keepData}) async {
    await _leave(
      keepData: keepData,
      end: ref.read(accountServiceProvider)!.signOut,
    );
  }

  Future<AccountProblem?> deleteAccount() async {
    final service = ref.read(accountServiceProvider)!;
    // Only the account whose data is on the screen.
    if (service.user?.id != _userId) return AccountProblem.failed;
    final problem = await service.deleteAccount();
    if (problem == null) await _leave(keepData: false, end: () async {});
    return problem;
  }

  Future<void> _leave({
    required bool keepData,
    required Future<void> Function() end,
  }) async {
    final session = ref.read(sessionProvider).requireValue;
    final opener = ref.read(databaseOpenerProvider);
    final sessions = ref.read(sessionProvider.notifier);
    // The running sync has to finish with the database before it closes.
    await _engine?.stop();
    await end();
    await sessions.switchTo(SessionKind.local);
    if (!keepData) {
      await opener.delete(
        SessionController.databaseName(SessionKind.account, session.userId),
      );
    }
  }
}
