import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/widgets.dart';
import '../lock/lock.dart';

/// Creates a file with [create], then lets the user save or share it.
Future<void> exportFile(
  BuildContext context,
  WidgetRef ref, {
  required String extension,
  required String mimeType,
  required Future<Result<Uint8List>> Function() create,
}) async {
  final l10n = context.l10n;
  final choice = await showModalBottomSheet<_Target>(
    context: context,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: Text(l10n.exportSave),
            onTap: () => Navigator.pop(context, _Target.save),
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(l10n.exportShare),
            onTap: () => Navigator.pop(context, _Target.share),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  showMessage(context, l10n.exportRunning);
  final name = ref.read(ledgerProvider).files.fileName(extension);
  final result = await create();
  if (!context.mounted) return;
  final bytes = switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => () {
      showMessage(context, failureText(l10n, failure));
      return null;
    }(),
  };
  if (bytes == null) return;
  final gateway = ref.read(fileGatewayProvider);
  final lock = ref.read(lockProvider.notifier);
  try {
    final saved = await lock.outside(
      () async => switch (choice) {
        _Target.save => await gateway.save(name, bytes, mimeType),
        _Target.share =>
          await gateway.share(name, bytes, mimeType).then((_) => false),
      },
    );
    if (!context.mounted) return;
    if (saved) {
      showMessage(context, l10n.exportSaved(name));
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  } on Exception {
    if (context.mounted) showMessage(context, l10n.exportFailed);
  }
}

enum _Target { save, share }
