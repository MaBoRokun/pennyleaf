import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/app/app.dart';
import 'package:pennyleaf/app/providers.dart';
import 'package:pennyleaf/data/open_database.dart';
import 'package:pennyleaf/data/platform/device_platform.dart';
import 'package:pennyleaf/data/platform/platform.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart' show Account, AccountType;

/// The main journeys on a device, with the real encrypted database, keystore,
/// preferences, isolates and notifications. Only two system dialogs are
/// replaced, because a test cannot operate them: the file picker and the
/// fingerprint prompt.
///
/// It needs a device without Pennyleaf. Flutter removes the app after the run,
/// together with its data.
///
/// All device tests are in this file, because Flutter builds, installs and
/// starts the app once per file, and a start on a simulator can hang.
void main() {
  // Device tests have no time limit by default.
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().defaultTestTimeout =
      const Timeout(Duration(minutes: 10));
  final files = _Files();
  final auth = _Auth();

  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final preferences = await SharedPreferencesStore.open();
    await tester.pumpWidget(
      ProviderScope(
        // A new key is a new process: nothing in memory survives.
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          databaseOpenerProvider.overrideWithValue(
            DatabaseFiles(keys: const SecureKeyStore()),
          ),
          preferencesStoreProvider.overrideWithValue(preferences),
          fileGatewayProvider.overrideWithValue(files),
          deviceAuthProvider.overrideWithValue(auth),
          screenPrivacyProvider.overrideWithValue(const DeviceScreenPrivacy()),
          remindersProvider.overrideWithValue(DeviceReminders()),
        ],
        child: const PennyleafApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('first launch to restore and lock', (tester) async {
    await launch(tester);

    // First launch and first account.
    await tester.until(find.text('Know where your money goes'));
    await tester.tapText('Start');
    // The database is filled with the first settings and categories.
    await tester.until(find.text('Add account'));
    await tester.tapText('Add account');
    await tester.fill('Name', 'Wallet');
    await tester.fill('Opening balance', '1000');
    await tester.tapText('Save');
    await tester.until(find.text('Wallet'));

    // An expense: amount, category, save.
    await tester.tapOn(find.byTooltip('Add entry'));
    await tester.tapText('4');
    await tester.tapText('2');
    await tester.tapText('Food');
    await tester.tapText('Save');
    await tester.until(find.textContaining('958.00'));

    // It is still there in a new process.
    await launch(tester);
    await tester.until(find.textContaining('958.00'));

    // A budget.
    await tester.tapText('Plan');
    await tester.tapText('Add budget');
    await tester.fill('Limit per month', '100');
    await tester.tapText('Save');
    await tester.until(find.textContaining('58.00 left'));

    // A recurring entry that starts today is created at once.
    await tester.tapText('Recurring');
    await tester.tapText('Add recurring entry');
    await tester.tapText('8');
    await tester.tapText('Home');
    await tester.tapText('Save');
    await tester.tapText('Overview');
    await tester.until(find.textContaining('950.00'));

    // Export, delete, import again.
    await tester.tapOn(find.byTooltip('Settings'));
    await tester.tapText('Export to CSV');
    await tester.tapText('Save to a file');
    await tester.until(find.textContaining('Saved pennyleaf-'));
    final csv = files.last!;
    expect(String.fromCharCodes(csv), contains('-42.00'));

    // Backup.
    await tester.tapText('Backup');
    await tester.tapText('Create a backup');
    await tester.enterText(find.byType(TextField).first, 'a good password');
    await tester.enterText(find.byType(TextField).last, 'a good password');
    await tester.tapText('Continue');
    await tester.tapText('Save to a file');
    await tester.until(
      find.textContaining('.pennyleaf'),
      timeout: const Duration(minutes: 1),
    );
    final backup = files.last!;
    expect(String.fromCharCodes(backup), isNot(contains('Wallet')));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // The own export brings nothing new.
    files.toPick = csv;
    await tester.tapText('Import from CSV');
    await tester.tapText('Choose a file');
    await tester.until(find.textContaining('duplicates too'));
    await tester.tapOn(find.textContaining('duplicates too'));
    await tester.tapText('Import 2 entries');
    await tester.until(find.text('2 entries imported'));
    await tester.tapText('Done');

    // Restoring brings back the state of the backup.
    files.toPick = backup;
    await tester.tapText('Backup');
    await tester.tapText('Restore');
    await tester.enterText(find.byType(TextField), 'a good password');
    await tester.tapText('Continue');
    await tester.tapOn(find.widgetWithText(TextButton, 'Restore'));
    await tester.until(
      find.text('Your data is restored.'),
      timeout: const Duration(minutes: 1),
    );

    // Lock: on, then a new start asks before it shows anything.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tapText('App lock');
    auth.outcome = AuthOutcome.cancelled;
    await launch(tester);
    await tester.until(find.text('Pennyleaf is locked'));
    expect(find.text('Wallet'), findsNothing);
    auth.outcome = AuthOutcome.success;
    await tester.tapText('Unlock');
    await tester.until(find.textContaining('950.00'));
  });

  testWidgets('the platform plugins answer', (tester) async {
    final reminders = DeviceReminders();
    // Schedules through the real plugin and time zone database.
    await reminders.schedule([
      (
        id: 1,
        at: DateTime.now().add(const Duration(days: 1)),
        title: 'Title',
        body: 'Body',
      ),
    ]);
    await reminders.schedule(const []);
    expect(await reminders.isAllowed(), isA<bool>());
    await const DeviceScreenPrivacy().setHidden(hidden: true);
    await const DeviceScreenPrivacy().setHidden(hidden: false);
    expect(await LocalDeviceAuth().canAuthenticate(), isA<bool>());
  });

  testWidgets('the device stores data encrypted with a key it can reopen', (
    _,
  ) async {
    final files = DatabaseFiles(keys: const SecureKeyStore());
    for (final run in [1, 2]) {
      final db = await files.open('encryption_check');
      if (run == 1) {
        await RecordStore(db).put(
          Account(
            id: 'a',
            name: 'Secret wallet',
            type: AccountType.cash,
            currency: Currency.of('UAH'),
          ),
        );
      }
      expect(await db.select(db.accounts).get(), hasLength(1));
      await db.close();
    }
    final File file = await files.file('encryption_check');
    final bytes = String.fromCharCodes(file.readAsBytesSync());
    expect(bytes, isNot(contains('Secret wallet')));
    expect(bytes, isNot(contains('SQLite format 3')));
    await files.delete('encryption_check');
  });
}

extension on WidgetTester {
  /// Waits for real work, such as the database isolate.
  Future<void> until(
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) break;
      await pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets);
    await pumpAndSettle();
  }

  Future<void> tapText(String text) => tapOn(find.text(text));

  Future<void> tapOn(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final end = DateTime.now().add(const Duration(seconds: 5));
      while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
        await pump(const Duration(milliseconds: 50));
      }
    }
    if (finder.evaluate().isEmpty) {
      final list = find
          .byWidgetPredicate(
            (w) =>
                w is Scrollable &&
                axisDirectionToAxis(w.axisDirection) == Axis.vertical,
          )
          .last;
      await drag(list, const Offset(0, 5000));
      await pumpAndSettle();
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await drag(list, const Offset(0, -200));
        await pumpAndSettle();
      }
    }
    final target = finder.last;
    if (target.hitTestable().evaluate().isEmpty) {
      await ensureVisible(target);
      await pumpAndSettle();
    }
    await tap(target);
    await pumpAndSettle();
  }

  Future<void> fill(String label, String text) async {
    await enterText(find.widgetWithText(TextField, label).first, text);
    // The keyboard would cover what comes next.
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await pumpAndSettle();
  }
}

final class _Files implements FileGateway {
  Uint8List? toPick;
  Uint8List? last;

  @override
  Future<Uint8List?> pick() async => toPick;

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    last = bytes;
    return true;
  }

  @override
  Future<void> share(String name, Uint8List bytes, String mimeType) async =>
      last = bytes;
}

final class _Auth implements DeviceAuth {
  AuthOutcome outcome = AuthOutcome.success;

  @override
  Future<bool> canAuthenticate() async => true;

  @override
  Future<AuthOutcome> authenticate(String reason) async => outcome;
}
