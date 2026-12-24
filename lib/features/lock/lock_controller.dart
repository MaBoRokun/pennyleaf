import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/platform/platform.dart';

@immutable
sealed class LockState {
  const LockState();
}

final class Unlocked extends LockState {
  const Unlocked({this.covered = false});

  /// The app is not in the foreground, so the app switcher may show it.
  final bool covered;
}

final class Locked extends LockState {
  const Locked({this.asking = false, this.problem});
  final bool asking;

  /// Why the last attempt failed. Null before the first one.
  final AuthOutcome? problem;
}

final lockProvider = NotifierProvider<LockController, LockState>(
  LockController.new,
);

/// Decides when the app is locked. It protects against someone who holds the
/// unlocked phone; docs/SECURITY.md lists what it does not protect against.
final class LockController extends Notifier<LockState> {
  /// A file picker or share sheet may take a while. After this long the app
  /// locks even so, because the phone may have changed hands.
  static const outsideLimit = Duration(minutes: 5);

  DateTime? _leftAt;
  int _outside = 0;

  bool get _enabled => ref.read(preferencesProvider).lockEnabled;

  @override
  LockState build() => _enabled ? const Locked() : const Unlocked();

  /// Runs something that opens another app's screen, such as a file picker.
  /// Coming back from it does not lock the app.
  Future<T> outside<T>(Future<T> Function() action) async {
    _outside++;
    try {
      return await action();
    } finally {
      _outside--;
    }
  }

  void onLifecycle(AppLifecycleState lifecycle) {
    final now = ref.read(clockProvider)();
    switch (lifecycle) {
      case AppLifecycleState.resumed:
        final leftAt = _leftAt;
        _leftAt = null;
        if (state is! Unlocked) return;
        final lock =
            _enabled && leftAt != null && _isTooLong(now.difference(leftAt));
        state = lock ? const Locked() : const Unlocked();
      case AppLifecycleState.inactive ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused:
        final preferences = ref.read(preferencesProvider);
        if (state is Unlocked) {
          state = Unlocked(
            covered: preferences.lockEnabled || preferences.hideAmounts,
          );
        }
        // Inactive alone is a permission dialog or the control centre.
        if (lifecycle != AppLifecycleState.inactive) _leftAt ??= now;
      case AppLifecycleState.detached:
        break;
    }
  }

  bool _isTooLong(Duration away) {
    // A clock set backwards must not keep the app open.
    if (away.isNegative) return true;
    final delay = Duration(
      seconds: ref.read(preferencesProvider).lockDelaySeconds,
    );
    final limit = _outside > 0 && delay < outsideLimit ? outsideLimit : delay;
    return away >= limit;
  }

  Future<void> unlock(String reason) async {
    if (state case Locked(asking: true) || Unlocked()) return;
    state = const Locked(asking: true);
    final outcome = await ref.read(deviceAuthProvider).authenticate(reason);
    // The prompt itself sends the app to the background on some devices.
    _leftAt = null;
    state = outcome == AuthOutcome.success
        ? const Unlocked()
        : Locked(problem: outcome);
  }

  /// Turns the lock on only after a successful check, so nobody locks
  /// themselves out of an app that their device cannot unlock.
  Future<AuthOutcome> enable(String reason) async {
    final auth = ref.read(deviceAuthProvider);
    if (!await auth.canAuthenticate()) return AuthOutcome.noCredentials;
    final outcome = await outside(() => auth.authenticate(reason));
    if (outcome == AuthOutcome.success) {
      await ref
          .read(preferencesProvider.notifier)
          .update((p) => p.copyWith(lockEnabled: true));
    }
    return outcome;
  }

  /// Turning the lock off needs the same proof as opening the app.
  Future<AuthOutcome> disable(String reason) async {
    final outcome = await outside(
      () => ref.read(deviceAuthProvider).authenticate(reason),
    );
    if (outcome == AuthOutcome.success) {
      await ref
          .read(preferencesProvider.notifier)
          .update((p) => p.copyWith(lockEnabled: false));
    }
    return outcome;
  }
}
