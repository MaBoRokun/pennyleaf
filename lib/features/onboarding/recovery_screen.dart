import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/database_opener.dart';
import '../../l10n/l10n.dart';
import '../../ui/brand.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../files/files.dart';

/// Shown when the database cannot be opened. Nothing is deleted here: a fresh
/// start only sets the old files aside.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({required this.problem, super.key});

  final DatabaseProblem problem;

  Future<bool> _agreed(BuildContext context) {
    final l10n = context.l10n;
    return confirm(
      context,
      title: l10n.recoveryFreshTitle,
      message: l10n.recoveryFreshText,
      action: l10n.recoveryFreshAction,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.read(sessionProvider.notifier);
    return Scaffold(
      body: BrandScreen(
        children: [
          Text(
            l10n.recoveryTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: Space.s),
          Text(switch (problem) {
            DatabaseProblem.keyLost => l10n.recoveryKeyLost,
            DatabaseProblem.unreadable => l10n.recoveryUnreadable,
          }, textAlign: TextAlign.center),
          const SizedBox(height: Space.l),
          FilledButton(onPressed: session.retry, child: Text(l10n.retry)),
          const SizedBox(height: Space.s),
          OutlinedButton(
            onPressed: () => restoreBackup(
              context,
              ref,
              prepare: () async {
                if (!await _agreed(context)) return false;
                await session.startFresh();
                return true;
              },
            ),
            child: Text(l10n.recoveryRestore),
          ),
          TextButton(
            onPressed: () async {
              if (await _agreed(context)) await session.startFresh();
            },
            child: Text(l10n.recoveryFresh),
          ),
        ],
      ),
    );
  }
}
