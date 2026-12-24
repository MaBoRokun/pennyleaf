import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/app/sync_controller.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/data/sync/account_service.dart';
import 'package:pennyleaf/data/sync/sync_config.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';

import '../support/app.dart';
import '../support/device.dart';
import '../support/fake_sync_server.dart';
import '../support/property.dart';
import '../support/world.dart';

final class FakeAccount implements AccountService {
  FakeAccount(SyncServer inner) : server = Connection(inner);

  final _events = StreamController<AccountEvent>.broadcast(sync: true);
  AccountProblem? problem;
  bool confirmsEmail = false;
  String nextUserId = 'user1';
  bool deleted = false;
  final resetsFor = <String>[];
  String? newPassword;

  @override
  AccountUser? user;
  @override
  final Connection server;
  @override
  Stream<AccountEvent> get events => _events.stream;

  void recover() {
    user = (id: 'user1', email: 'me@example.test');
    _events.add(AccountEvent.passwordRecovery);
  }

  @override
  Future<AccountProblem?> signIn(String email, String password) async {
    if (problem == null) user = (id: nextUserId, email: email);
    return problem;
  }

  @override
  Future<AccountProblem?> signUp(String email, String password) async {
    if (confirmsEmail) return null;
    return signIn(email, password);
  }

  @override
  Future<AccountProblem?> requestPasswordReset(String email) async {
    resetsFor.add(email);
    return null;
  }

  @override
  Future<AccountProblem?> changePassword(String password) async {
    newPassword = password;
    return null;
  }

  @override
  Future<void> signOut() async => user = null;

  @override
  Future<AccountProblem?> deleteAccount() async {
    if (problem == null) deleted = true;
    return problem;
  }
}

void main() {
  late TestApp app;
  late FakeSyncServer server;
  late FakeAccount account_;

  Future<void> start(WidgetTester tester, {bool local = true}) async {
    tester.useScreen(const Size(400, 1000));
    server = FakeSyncServer();
    account_ = FakeAccount(server);
    app = TestApp()..account = account_;
    if (local) await app.prepareEmpty();
    await tester.start(app);
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.open('/settings/sync');
    await tester.enterField('Email', 'me@example.test');
    await tester.enterField('Password', 'long enough');
    await tester.tapOn(find.widgetWithText(FilledButton, 'Sign in'));
  }

  testWidgets('does not exist without a configured server', (tester) async {
    tester.useScreen(const Size(400, 900));
    app = TestApp();
    await app.prepareEmpty();
    await tester.start(app);
    await tester.open('/settings');
    await tester.reveal(find.text('Import from CSV'));
    expect(find.text('Sync'), findsNothing);
  });

  testWidgets('explains problems and confirms new addresses', (tester) async {
    await start(tester);
    account_.problem = AccountProblem.wrongCredentials;
    await signIn(tester);
    expect(find.text('The email or password is wrong.'), findsOneWidget);
    account_.problem = null;
    await tester.tapText('Create account');
    account_.confirmsEmail = true;
    await tester.tapOn(find.widgetWithText(FilledButton, 'Create account'));
    expect(find.textContaining('Open the link in the email'), findsOneWidget);
    await tester.tapText('Sign in');
    await tester.tapText('Forgot your password?');
    expect(account_.resetsFor, ['me@example.test']);
    expect(find.textContaining('email with a link'), findsOneWidget);
  });

  testWidgets('first sign-in copies local data and keeps it', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense('t', -100, accountId: 'cash', payee: 'Local'),
      ),
    );
    await signIn(tester);
    expect(find.textContaining('Copy the data of this device'), findsOneWidget);
    await tester.tapText('Copy');
    await tester.pump(SyncController.changeDelay);
    await tester.pumpAndSettle();
    expect(find.text('Local'), findsOneWidget);
    expect(server.records, contains(('transaction', 't')));
    expect(app.preferences.value.session, SessionKind.account);

    await tester.open('/settings/sync');
    expect(find.text('Everything is synced'), findsOneWidget);
    await tester.tapText('Sign out');
    await tester.tapText('Keep');
    expect(app.preferences.value.session, SessionKind.local);
    expect(find.text('Local'), findsOneWidget, reason: 'local copy stays');
    expect(app.databases.names, contains('account-user1'));
  });

  testWidgets('copies nothing before the account was fetched', (tester) async {
    await start(tester);
    account_.server.offline = true;
    await signIn(tester);
    await tester.tapText('Copy');
    expect(find.textContaining('Nothing was copied.'), findsOneWidget);
    expect((await tester.ledger.accounts.all()), isEmpty);
    account_.server.offline = false;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    await tester.tapText('Start');
    await tester.open('/settings/sync');
    await tester.tapOn(find.byIcon(Icons.drive_file_move_outline));
    expect(await tester.ledger.accounts.all(), hasLength(2));
  });

  testWidgets('a new device fetches the account and skips the setup', (
    tester,
  ) async {
    await start(tester, local: false);
    final other = Device('other', server);
    await other.w.seed();
    ok(await other.w.transactions.save(expense('t', -5, payee: 'Elsewhere')));
    await other.sync();
    await tester.tapText('Start');
    await signIn(tester);
    expect(find.text('Elsewhere'), findsOneWidget);
    expect(find.text('Know where your money goes'), findsNothing);
    await other.w.close();
  });

  testWidgets('changes are sent after a moment, and again after a failure', (
    tester,
  ) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    ok(await tester.ledger.accounts.save(account('a')));
    account_.server.offline = true;
    await tester.pump(SyncController.changeDelay);
    await tester.pumpAndSettle();
    expect(server.records, isNot(contains(('account', 'a'))));
    await tester.open('/settings/sync');
    expect(find.textContaining('No connection'), findsOneWidget);
    account_.server.offline = false;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(server.records, contains(('account', 'a')));
    expect(find.text('Everything is synced'), findsOneWidget);
  });

  testWidgets('returning to the app fetches changes at once', (tester) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    // The app sends its own first changes before anything else happens.
    await tester.pump(SyncController.changeDelay);
    await tester.pumpAndSettle();
    final other = Device('other', server);
    await other.sync();
    ok(await other.w.accounts.save(account('new', name: 'From the tablet')));
    await other.sync();
    await tester.pump(const Duration(minutes: 20));
    expect(find.text('From the tablet'), findsNothing);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('From the tablet'), findsWidgets);
    await other.w.close();
  });

  testWidgets('signing out warns about unsent changes', (tester) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    account_.server.offline = true;
    ok(await tester.ledger.accounts.save(account('a')));
    await tester.pumpAndSettle();
    await tester.open('/settings/sync');
    await tester.tapText('Sign out');
    expect(find.textContaining('not been sent yet'), findsOneWidget);
    await tester.tapText('Remove');
    expect(app.databases.names, isNot(contains('account-user1')));
    expect(account_.user, isNull);
    expect(find.text('Cash'), findsWidgets);
  });

  testWidgets('conflicts can be restored or dismissed', (tester) async {
    await start(tester);
    final other = Device('other', server);
    await other.w.seed();
    for (final id in ['t', 'u']) {
      ok(await other.w.transactions.save(expense(id, -5, payee: 'Old $id')));
    }
    await other.sync();
    await signIn(tester);
    await tester.tapText('Cancel');
    for (final id in ['t', 'u']) {
      ok(await other.w.transactions.save(expense(id, -5, payee: 'Other $id')));
      ok(
        await tester.ledger.transactions.save(
          expense(id, -5, payee: 'Mine $id'),
        ),
      );
    }
    await other.sync();
    await tester.open('/settings/sync');
    await tester.tapText('Sync now');
    expect(find.text('2 versions were replaced'), findsOneWidget);
    await tester.tapText('Conflicts');
    expect(find.textContaining('Other t'), findsOneWidget);
    await tester.tapText('Restore this version');
    await tester.tapText('Dismiss');
    expect(find.text('No conflicts'), findsOneWidget);
    final all = await tester.ledger.transactions.list(
      const TransactionFilter(),
    );
    expect(all.where((t) => t.payee.startsWith('Other')), hasLength(1));
    await other.w.close();
  });

  testWidgets('an ended session asks to sign in and keeps the data', (
    tester,
  ) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    ok(await tester.ledger.accounts.save(account('a', name: 'Kept')));
    account_.server.problem = SyncProblem.signedOut;
    await tester.pump(SyncController.changeDelay);
    await tester.pumpAndSettle();
    expect(find.text('Kept'), findsOneWidget);
    await tester.open('/settings/sync');
    expect(find.textContaining('Your session ended'), findsOneWidget);
    expect(find.text('Forgot your password?'), findsOneWidget);
    account_.server.problem = null;
    await signIn(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.records, contains(('account', 'a')));
  });

  testWidgets('data of one account never reaches another', (tester) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    account_.server.offline = true;
    ok(await tester.ledger.accounts.save(account('secret')));
    await tester.pump(SyncController.changeDelay);

    // The session ends, and somebody else signs in on this phone.
    final other = FakeSyncServer();
    account_.server
      ..inner = other
      ..offline = false;
    account_.user = (id: 'user2', email: 'other@example.test');
    await tester.pump(const Duration(minutes: 20));
    await tester.pumpAndSettle();
    expect(other.records, isEmpty);
    await tester.open('/settings/sync');
    await tester.tapText('Sync now');
    expect(other.records, isEmpty);
    expect(find.textContaining('Your session ended'), findsOneWidget);

    account_.nextUserId = 'user2';
    await signIn(tester);
    expect(await tester.ledger.accounts.all(), isEmpty);
    expect(app.preferences.value.accountUserId, 'user2');
    expect(
      app.databases.names,
      containsAll(['account-user1', 'account-user2']),
    );
  });

  testWidgets('deleting the account removes the copy on the device', (
    tester,
  ) async {
    await start(tester);
    await signIn(tester);
    await tester.tapText('Cancel');
    await tester.tapText('Start');
    await tester.open('/settings/sync');
    account_.problem = AccountProblem.offline;
    await tester.tapText('Delete account');
    await tester.tapOn(find.widgetWithText(TextButton, 'Delete account'));
    expect(find.textContaining('no connection to the server'), findsOneWidget);
    expect(app.databases.names, contains('account-user1'));
    account_.problem = null;
    await tester.tapText('Delete account');
    await tester.tapOn(find.widgetWithText(TextButton, 'Delete account'));
    expect(account_.deleted, isTrue);
    expect(app.databases.names, isNot(contains('account-user1')));
    expect(app.preferences.value.session, SessionKind.local);
  });

  testWidgets('the link in a reset email opens the new password form', (
    tester,
  ) async {
    await start(tester);
    account_.recover();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'short');
    await tester.tapText('Save');
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'a new password');
    await tester.tapText('Save');
    expect(account_.newPassword, 'a new password');
    expect(app.preferences.value.session, SessionKind.account);
  });

  forAll('retries wait longer each time, up to a limit', (r) {
    for (var failures = 0; failures < 20; failures++) {
      final delay = SyncController.retryDelay(failures, r);
      final full = 5 * (1 << failures.clamp(0, 10));
      final capped = full > 900 ? 900 : full;
      expect(
        delay.inMilliseconds,
        inInclusiveRange(capped * 500, capped * 1000),
      );
    }
  });

  test('only a safe configuration is accepted', () {
    SyncConfig? parse(String url, String key, {bool debug = false}) =>
        SyncConfig.parse(url: url, key: key, isDebug: debug);
    expect(parse('', ''), isNull);
    expect(parse('https://x.supabase.co', 'sb_publishable_1'), isNotNull);
    expect(parse('http://10.0.2.2:54321', 'k', debug: true), isNotNull);
    for (final (url, key, debug) in [
      ('http://10.0.2.2:54321', 'k', false),
      ('http://example.com', 'k', true),
      ('https://x.supabase.co', 'sb_secret_1', false),
      ('https://x.supabase.co', '', false),
      ('nonsense', 'k', true),
    ]) {
      expect(() => parse(url, key, debug: debug), throwsArgumentError);
    }
  });
}
