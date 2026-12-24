import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/sync_controller.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'account_text.dart';

/// Opened by the link in the password reset email.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_password.text.length < 8) {
      setState(() => _problem = l10n.passwordTooShort);
      return;
    }
    setState(() => _busy = true);
    final service = ref.read(accountServiceProvider)!;
    final sync = ref.read(syncProvider.notifier);
    final problem = await service.changePassword(_password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      setState(() => _problem = accountProblemText(l10n, problem));
      return;
    }
    // The link has signed the user in.
    if (service.user != null) await sync.openAccount();
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newPassword)),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.m),
          children: [
            TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: l10n.newPassword,
                errorText: _problem,
                errorMaxLines: 3,
              ),
              onSubmitted: _busy ? null : (_) => _save(),
            ),
            const SizedBox(height: Space.m),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
