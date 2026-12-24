import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'export.dart';
import 'restore.dart';

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final password = await askPassword(context, isNew: true);
    if (password == null || !context.mounted) return;
    await exportFile(
      context,
      ref,
      extension: 'pennyleaf',
      mimeType: 'application/octet-stream',
      create: () => ref.read(ledgerProvider).files.createBackup(password),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupTitle)),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            Text(l10n.backupText),
            const SizedBox(height: Space.m),
            FilledButton.icon(
              onPressed: () => _create(context, ref),
              icon: const Icon(Icons.lock_outline),
              label: Text(l10n.backupCreate),
            ),
            const SizedBox(height: Space.xl),
            Text(l10n.restoreText),
            const SizedBox(height: Space.m),
            OutlinedButton.icon(
              onPressed: () => restoreBackup(
                context,
                ref,
                prepare: () => confirm(
                  context,
                  title: l10n.restoreConfirmTitle,
                  message: l10n.restoreConfirmText,
                  action: l10n.restoreAction,
                ),
              ),
              icon: const Icon(Icons.settings_backup_restore),
              label: Text(l10n.restoreAction),
            ),
          ],
        ),
      ),
    );
  }
}
