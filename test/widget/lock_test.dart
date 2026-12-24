import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/platform/platform.dart';
import 'package:pennyleaf/data/preferences.dart';

import '../support/app.dart';

void main() {
  late TestApp app;

  Future<void> start(
    WidgetTester tester, {
    AuthOutcome outcome = AuthOutcome.success,
    int delay = 60,
    bool enabled = true,
  }) async {
    tester.useScreen(const Size(400, 900));
    app = TestApp(
      preferences: Preferences(lockEnabled: enabled, lockDelaySeconds: delay),
    );
    app.auth.outcome = outcome;
    await app.prepareEmpty();
    await tester.start(app);
  }

  void send(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  void away(WidgetTester tester) => send(tester, [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  void back(WidgetTester tester) => send(tester, [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  Future<void> leave(WidgetTester tester) async {
    away(tester);
    await tester.pump();
  }

  Future<void> comeBack(WidgetTester tester) async {
    back(tester);
    await tester.pumpAndSettle();
  }

  final locked = find.text('Pennyleaf is locked');

  testWidgets('asks at the start and opens after success', (tester) async {
    await start(tester);
    expect(app.auth.asked, 1);
    expect(locked, findsNothing);
    expect(app.privacy.hidden, isTrue);
  });

  testWidgets('a cancelled prompt does not come back by itself', (
    tester,
  ) async {
    await start(tester, outcome: AuthOutcome.cancelled);
    expect(locked, findsOneWidget);
    expect(find.text('Cash'), findsNothing);
    expect(app.auth.asked, 1);
    await leave(tester);
    await comeBack(tester);
    expect(app.auth.asked, 1);
    app.auth.outcome = AuthOutcome.success;
    await tester.tapText('Unlock');
    expect(find.text('Cash'), findsWidgets);
  });

  for (final (outcome, message) in [
    (AuthOutcome.lockedOut, 'Too many attempts'),
    (AuthOutcome.noCredentials, 'no screen lock'),
    (AuthOutcome.unavailable, 'could not check'),
  ]) {
    testWidgets('explains ${outcome.name}', (tester) async {
      await start(tester, outcome: outcome);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.text('Cash'), findsNothing);
    });
  }

  testWidgets('locks only after the chosen delay', (tester) async {
    await start(tester);
    app.auth.outcome = AuthOutcome.cancelled;
    await leave(tester);
    app.now = app.now.add(const Duration(seconds: 59));
    await comeBack(tester);
    expect(locked, findsNothing);
    await leave(tester);
    app.now = app.now.add(const Duration(seconds: 60));
    await comeBack(tester);
    expect(locked, findsOneWidget);
  });

  testWidgets('a clock set backwards locks', (tester) async {
    await start(tester);
    app.auth.outcome = AuthOutcome.cancelled;
    await leave(tester);
    app.now = app.now.subtract(const Duration(days: 365));
    await comeBack(tester);
    expect(locked, findsOneWidget);
  });

  testWidgets('hides the content while the app is in the switcher', (
    tester,
  ) async {
    await start(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Cash'), findsNothing);
    await comeBack(tester);
    expect(find.text('Cash'), findsWidgets);
  });

  testWidgets('the file picker does not cause a lock loop', (tester) async {
    await start(tester, delay: 0);
    app.auth.outcome = AuthOutcome.cancelled;
    app.files
      ..toPick = Uint8List.fromList('date,amount\n2026-12-01,-5'.codeUnits)
      ..whileOpen = () {
        away(tester);
        app.now = app.now.add(const Duration(minutes: 2));
        back(tester);
      };
    await tester.push('/settings/import');
    await tester.tapText('Choose a file');
    expect(locked, findsNothing);
    await tester.reveal(find.text('Preview'));
    expect(find.text('Preview'), findsOneWidget);
  });

  testWidgets('a long stay in the file picker locks after all', (tester) async {
    await start(tester, delay: 0);
    app.auth.outcome = AuthOutcome.cancelled;
    app.files.whileOpen = () {
      away(tester);
      app.now = app.now.add(const Duration(minutes: 5));
      back(tester);
    };
    await tester.push('/settings/import');
    await tester.tapText('Choose a file');
    expect(locked, findsOneWidget);
  });

  testWidgets('back and deep links do not get past the lock', (tester) async {
    await start(tester);
    await tester.push('/accounts/cash');
    app.auth.outcome = AuthOutcome.cancelled;
    await leave(tester);
    app.now = app.now.add(const Duration(hours: 1));
    await comeBack(tester);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.open('/accounts/card');
    expect(locked, findsOneWidget);
    expect(find.text('Correct the balance'), findsNothing);

    app.auth.outcome = AuthOutcome.success;
    await tester.tapText('Unlock');
    expect(find.text('Card'), findsWidgets);
    expect(find.text('Correct the balance'), findsOneWidget);
  });

  testWidgets('turning it on needs a device credential and a check', (
    tester,
  ) async {
    await start(tester, enabled: false);
    app.auth.available = false;
    await tester.open('/settings');
    await tester.tapText('App lock');
    expect(find.textContaining('no screen lock'), findsOneWidget);
    expect(app.preferences.value.lockEnabled, isFalse);

    app.auth.available = true;
    app.preferences.full = true;
    await tester.tapText('App lock');
    final lock = find.widgetWithText(SwitchListTile, 'App lock');
    expect(
      tester.widget<SwitchListTile>(lock).value,
      isFalse,
      reason: 'not stored, so it must not look switched on',
    );
    app.preferences.full = false;
    await tester.tapText('App lock');
    expect(app.preferences.value.lockEnabled, isTrue);
    await tester.tapText('At once');
    expect(app.preferences.value.lockDelaySeconds, 0);

    app.auth.outcome = AuthOutcome.cancelled;
    await tester.tapText('App lock');
    expect(app.preferences.value.lockEnabled, isTrue, reason: 'needs proof');
    app.auth.outcome = AuthOutcome.success;
    await tester.tapText('App lock');
    expect(app.preferences.value.lockEnabled, isFalse);
  });
}
