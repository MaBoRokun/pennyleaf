import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/sync_controller.dart';
import '../../data/preferences.dart';
import '../../data/sync/account_service.dart';
import '../../data/sync/sync_server.dart';
import '../../domain/failure.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'account_text.dart';

/// Sign-in form, or the state of sync when an account is open.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(accountServiceProvider);
    final status = ref.watch(syncProvider);
    final needsSignIn =
        status is SyncOff ||
        status is SyncFailed && status.problem == SyncProblem.signedOut;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.sync)),
      body: service == null
          ? const SizedBox.shrink()
          : ContentWidth(
              child: ListView(
                padding: const EdgeInsets.all(Space.m),
                children: [
                  if (needsSignIn) _SignIn(service: service),
                  if (status is! SyncOff) _Status(status: status),
                ],
              ),
            ),
    );
  }
}

class _SignIn extends ConsumerStatefulWidget {
  const _SignIn({required this.service});

  final AccountService service;

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _message = null;
    });
    final email = _email.text.trim();
    final problem = _creating
        ? await widget.service.signUp(email, _password.text)
        : await widget.service.signIn(email, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      setState(() => _message = accountProblemText(l10n, problem));
    } else if (widget.service.user == null) {
      setState(() => _message = l10n.accountConfirmEmail);
    } else {
      await _open();
    }
  }

  /// Opens the account and offers to bring the data of this device along.
  Future<void> _open() async {
    final l10n = context.l10n;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final session = ref.read(sessionProvider).value;
    final hasLocalData =
        session?.kind == SessionKind.local &&
        (await session!.ledger.accounts.all()).isNotEmpty;
    if (!mounted) return;
    final copy =
        hasLocalData &&
        await confirm(
          context,
          title: l10n.copyTitle,
          message: l10n.copyText,
          action: l10n.copyAction,
          destructive: false,
        );
    await container.read(syncProvider.notifier).openAccount();
    router.go(Routes.home);
    if (!copy) return;
    // Read again: the controller now belongs to the account's database.
    final result = await container.read(syncProvider.notifier).copyLocalData();
    messenger.showSnackBar(SnackBar(content: Text(_copyText(l10n, result))));
  }

  Future<void> _forgot() async {
    final l10n = context.l10n;
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _message = l10n.accountInvalidEmail);
      return;
    }
    final problem = await widget.service.requestPasswordReset(email);
    if (!mounted) return;
    setState(
      () => _message = problem == null
          ? l10n.resetSent
          : accountProblemText(l10n, problem),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.syncIntro),
          const SizedBox(height: Space.m),
          ChoiceBar(
            choices: {false: l10n.signIn, true: l10n.signUp},
            selected: _creating,
            onSelected: (v) => setState(() {
              _creating = v;
              _message = null;
            }),
          ),
          const SizedBox(height: Space.m),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.email),
          ),
          const SizedBox(height: Space.s),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: [
              _creating ? AutofillHints.newPassword : AutofillHints.password,
            ],
            decoration: InputDecoration(
              labelText: l10n.password,
              helperText: _creating ? l10n.passwordTooShort : null,
            ),
            onSubmitted: _busy ? null : (_) => _submit(),
          ),
          if (_message case final text?)
            Padding(
              padding: const EdgeInsets.only(top: Space.s),
              child: Semantics(liveRegion: true, child: Text(text)),
            ),
          const SizedBox(height: Space.m),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_creating ? l10n.signUp : l10n.signIn),
          ),
          if (!_creating)
            TextButton(
              onPressed: _busy ? null : _forgot,
              child: Text(l10n.forgotPassword),
            ),
        ],
      ),
    );
  }
}

String _copyText(
  AppLocalizations l10n,
  ({SyncProblem? problem, AppFailure? failure}) result,
) => switch (result) {
  (problem: final problem?, failure: _) =>
    '${l10n.copyNotDone} ${syncProblemText(l10n, problem)}',
  (problem: _, failure: final failure?) => failureText(l10n, failure),
  _ => l10n.copyDone,
};

class _Status extends ConsumerWidget {
  const _Status({required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final counts = ref.watch(syncCountsProvider).value;
    final conflicts = ref.watch(conflictsProvider).value ?? const [];
    final email = ref.watch(accountServiceProvider)?.user?.email;
    final controller = ref.read(syncProvider.notifier);
    final (icon, text) = switch (status) {
      SyncRunning() => (Icons.sync, l10n.syncRunning),
      SyncFailed(:final problem) => (
        Icons.sync_problem,
        syncProblemText(l10n, problem),
      ),
      _ when (counts?.waiting ?? 0) > 0 => (
        Icons.cloud_upload_outlined,
        l10n.syncWaiting(counts!.waiting),
      ),
      _ => (Icons.cloud_done_outlined, l10n.syncUpToDate),
    };
    final last = counts?.lastSuccess;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Semantics(liveRegion: true, child: Text(text)),
          subtitle: Text(
            [
              ?email,
              if (last != null)
                l10n.syncLast(
                  DateFormat.yMMMd(context.format.locale).add_Hm().format(last),
                ),
            ].join('\n'),
          ),
        ),
        if ((counts?.refused ?? 0) > 0)
          Text(
            l10n.syncRefused(counts!.refused),
            style: TextStyle(color: Tokens.of(context).warning),
          ),
        const SizedBox(height: Space.s),
        FilledButton.icon(
          onPressed: status is SyncRunning ? null : controller.syncNow,
          icon: const Icon(Icons.sync),
          label: Text(l10n.syncNow),
        ),
        const SizedBox(height: Space.m),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.call_split),
          title: Text(l10n.conflicts),
          subtitle: Text(l10n.conflictsCount(conflicts.length)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.syncConflicts),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.drive_file_move_outline),
          title: Text(l10n.copyTitle),
          onTap: () async {
            final result = await controller.copyLocalData();
            if (!context.mounted) return;
            showMessage(context, _copyText(l10n, result));
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout),
          title: Text(l10n.signOut),
          onTap: () => _signOut(context, ref, counts?.waiting ?? 0),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.delete_forever_outlined),
          iconColor: Theme.of(context).colorScheme.error,
          textColor: Theme.of(context).colorScheme.error,
          title: Text(l10n.accountDeletion),
          onTap: () => _deleteAccount(context, ref),
        ),
      ],
    );
  }

  Future<void> _signOut(
    BuildContext context,
    WidgetRef ref,
    int waiting,
  ) async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final keep = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(l10n.signOutTitle),
        content: Text(
          [
            if (waiting > 0) l10n.signOutUnsynced(waiting),
            l10n.signOutText,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.signOutRemove),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.signOutKeep),
          ),
        ],
      ),
    );
    if (keep == null) return;
    await ref.read(syncProvider.notifier).signOut(keepData: keep);
    router.go(Routes.home);
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final agreed = await confirm(
      context,
      title: l10n.accountDeletionTitle,
      message: l10n.accountDeletionText,
      action: l10n.accountDeletion,
    );
    if (!agreed) return;
    final problem = await ref.read(syncProvider.notifier).deleteAccount();
    if (problem == null) {
      router.go(Routes.home);
    } else if (context.mounted) {
      showMessage(context, accountProblemText(l10n, problem));
    }
  }
}
