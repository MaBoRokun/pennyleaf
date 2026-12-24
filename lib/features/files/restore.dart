import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/ledger.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../lock/lock.dart';

/// Asks for a backup file and its password and restores it. [prepare] runs in
/// between, once the file is chosen, and may stop the restore.
///
/// It keeps working after [context] is gone, because opening another database
/// replaces the screen that started it.
Future<void> restoreBackup(
  BuildContext context,
  WidgetRef ref, {
  Future<bool> Function()? prepare,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context, listen: false);
  void say(String text, {bool persist = false}) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), persist: persist));

  final file = await container
      .read(lockProvider.notifier)
      .outside(container.read(fileGatewayProvider).pick);
  if (file == null || !context.mounted) return;
  final password = await askPassword(context, isNew: false);
  if (password == null) return;
  if (prepare != null && !await prepare()) return;
  // If [prepare] opened another database, the screen changes in this frame.
  await WidgetsBinding.instance.endOfFrame;
  final Ledger ledger = container.read(ledgerProvider);
  Future<Result<void>> run() => ledger.files.restoreBackup(file, password);
  final Result<void> result;
  if (navigator.mounted) {
    result = await showWorking(navigator, l10n.restoreRunning, run);
  } else {
    // The screen that started this is gone, so there is nothing to cover.
    say(l10n.restoreRunning, persist: true);
    result = await run();
  }
  say(switch (result) {
    Ok() => l10n.restoreDone,
    Err(:final failure) => failureText(l10n, failure),
  });
}

/// A new password has to be typed twice. Returns null when cancelled.
Future<String?> askPassword(BuildContext context, {required bool isNew}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(isNew: isNew),
    );

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.isNew});

  final bool isNew;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  static const _minLength = 8;

  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _visible = false;
  String? _problem;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final password = _first.text;
    final problem = !widget.isNew
        ? (password.isEmpty ? l10n.passwordEmpty : null)
        : password.length < _minLength
        ? l10n.passwordTooShort
        : password != _second.text
        ? l10n.passwordMismatch
        : null;
    if (problem == null) {
      Navigator.pop(context, password);
    } else {
      setState(() => _problem = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.isNew ? l10n.passwordNewTitle : l10n.passwordTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.isNew) ...[
              Text(l10n.passwordWarning),
              const SizedBox(height: Space.m),
            ],
            TextField(
              controller: _first,
              autofocus: true,
              obscureText: !_visible,
              onSubmitted: widget.isNew ? null : (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.password,
                errorText: _problem,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: _visible ? l10n.passwordHide : l10n.passwordShow,
                  onPressed: () => setState(() => _visible = !_visible),
                  icon: Icon(
                    _visible ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
            ),
            if (widget.isNew) ...[
              const SizedBox(height: Space.s),
              TextField(
                controller: _second,
                obscureText: !_visible,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(labelText: l10n.passwordRepeat),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.continueAction)),
      ],
    );
  }
}
