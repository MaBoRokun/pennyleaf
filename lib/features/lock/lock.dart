import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/platform/platform.dart';
import '../../l10n/l10n.dart';
import '../../ui/brand.dart';
import '../../ui/theme.dart';
import 'lock_controller.dart';

export 'lock_controller.dart' show Locked, lockProvider;

/// Covers the whole app while it is locked. It sits above the navigator, so a
/// deep link opens its screen underneath and appears after unlocking.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      preferencesProvider.select((p) => p.lockEnabled || p.hideAmounts),
      (_, hidden) => ref.read(screenPrivacyProvider).setHidden(hidden: hidden),
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(lockProvider.notifier);
    final before = ref.read(lockProvider);
    controller.onLifecycle(state);
    // Ask once per locking. After a cancelled prompt the user presses the
    // button, or cancelling would open the prompt again.
    if (before is! Locked) _ask();
  }

  // While locked, neither the back button nor the back gesture may reach the
  // screens underneath.
  @override
  Future<bool> didPopRoute() async => ref.read(lockProvider) is Locked;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      ref.read(lockProvider) is Locked;

  void _ask() {
    if (!mounted || ref.read(lockProvider) is! Locked) return;
    ref.read(lockProvider.notifier).unlock(context.l10n.lockReason);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lockProvider);
    final hidden = switch (state) {
      Locked() => true,
      Unlocked(:final covered) => covered,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: hidden,
          child: ExcludeSemantics(
            excluding: hidden,
            child: Offstage(offstage: hidden, child: widget.child),
          ),
        ),
        switch (state) {
          Locked() => _LockScreen(state: state, onUnlock: _ask),
          Unlocked(covered: true) => const BrandScreen(),
          Unlocked() => const SizedBox.shrink(),
        },
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.state, required this.onUnlock});

  final Locked state;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final message = switch (state.problem) {
      null || AuthOutcome.success => null,
      AuthOutcome.cancelled => l10n.lockCancelled,
      AuthOutcome.lockedOut => l10n.lockLockedOut,
      AuthOutcome.noCredentials => l10n.lockNoCredentials,
      AuthOutcome.unavailable => l10n.lockUnavailable,
    };
    return BrandScreen(
      children: [
        Text(
          l10n.lockTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (message != null) ...[
          const SizedBox(height: Space.s),
          Semantics(
            liveRegion: true,
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
        const SizedBox(height: Space.l),
        FilledButton.icon(
          onPressed: state.asking ? null : onUnlock,
          icon: const Icon(Icons.lock_open),
          label: Text(l10n.unlock),
        ),
      ],
    );
  }
}
