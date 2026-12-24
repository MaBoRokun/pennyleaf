import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/app/app.dart';
import 'package:pennyleaf/app/providers.dart';
import 'package:pennyleaf/app/router.dart';
import 'package:pennyleaf/app/sync_controller.dart';
import 'package:pennyleaf/data/database.dart';
import 'package:pennyleaf/data/database_opener.dart';
import 'package:pennyleaf/data/ledger.dart';
import 'package:pennyleaf/data/platform/platform.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/sample_data.dart';
import 'package:pennyleaf/data/sync/account_service.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/entities.dart' as domain;
import 'package:pennyleaf/features/transactions/keypad.dart';
import 'package:sqlite3/sqlite3.dart' show Database, sqlite3;

import 'world.dart';
import 'world.dart' as world show account;

/// [world.account] under a name that does not clash with [TestApp.account].
const testAccount = world.account;

/// Databases that live as long as the test, like files do on a device.
final class MemoryDatabases implements DatabaseOpener {
  final _raw = <String, Database>{};
  Iterable<String> get names => _raw.keys;
  DatabaseProblem? problem;
  bool setAsideCalled = false;

  @override
  Future<AppDatabase> open(String name) async {
    if (problem case final p?) throw DatabaseUnavailable(p);
    // Streams close at once instead of a moment later, which would leave a
    // timer behind when a widget test ends.
    return AppDatabase(
      DatabaseConnection(
        NativeDatabase.opened(
          _raw[name] ??= sqlite3.openInMemory(),
          closeUnderlyingOnClose: false,
        ),
        closeStreamsSynchronously: true,
      ),
    );
  }

  @override
  Future<void> setAside(DateTime now) async {
    setAsideCalled = true;
    problem = null;
    _raw.clear();
  }

  @override
  Future<void> delete(String name) async => _raw.remove(name);
}

final class MemoryPreferences implements PreferencesStore {
  MemoryPreferences([this.value = const Preferences()]);
  Preferences value;
  bool full = false;

  @override
  Preferences read() => value;
  @override
  Future<void> write(Preferences value) async {
    if (full) throw const FileSystemException('No space left on device');
    this.value = value;
  }
}

final class FakeFiles implements FileGateway {
  Uint8List? toPick;
  final saved = <String, Uint8List>{};

  /// Runs while the picker is open, to imitate leaving the app.
  void Function()? whileOpen;
  bool full = false;

  @override
  Future<Uint8List?> pick() async {
    whileOpen?.call();
    return toPick;
  }

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    whileOpen?.call();
    if (full) throw const FileSystemException('No space left on device');
    saved[name] = bytes;
    return true;
  }

  @override
  Future<void> share(String name, Uint8List bytes, String mimeType) async =>
      saved['shared $name'] = bytes;
}

final class FakeAuth implements DeviceAuth {
  AuthOutcome outcome = AuthOutcome.success;
  bool available = true;
  int asked = 0;

  @override
  Future<bool> canAuthenticate() async => available;
  @override
  Future<AuthOutcome> authenticate(String reason) async {
    asked++;
    return outcome;
  }
}

final class FakePrivacy implements ScreenPrivacy {
  bool hidden = false;

  @override
  Future<void> setHidden({required bool hidden}) async => this.hidden = hidden;
}

final class FakeReminders implements Reminders {
  bool allowed = true;
  int asked = 0;
  final shown = <Reminder>[];
  List<Reminder> scheduled = [];

  @override
  Future<bool> requestPermission() async {
    asked++;
    return allowed;
  }

  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<void> show(Reminder reminder) async => shown.add(reminder);
  @override
  Future<void> schedule(List<Reminder> reminders) async =>
      scheduled = reminders;
}

/// The whole app over in-memory databases and fake platform services.
final class TestApp {
  TestApp({DateTime? now, Preferences preferences = const Preferences()})
    : now = now ?? DateTime(2026, 12, 24, 12),
      preferences = MemoryPreferences(preferences) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  DateTime now;
  final databases = MemoryDatabases();
  final MemoryPreferences preferences;
  final files = FakeFiles();
  final auth = FakeAuth();
  final privacy = FakePrivacy();
  final reminders = FakeReminders();
  AccountService? account;

  /// Slow background work ends when this completes.
  Future<void>? backgroundWork;
  int _nextId = 0;

  CalendarDate get today => CalendarDate.of(now);

  /// Fills the local database before the app starts.
  Future<void> prepare(Future<void> Function(Ledger ledger) fill) async {
    final ledger = Ledger(
      await databases.open('local'),
      clock: () => now,
      newId: () => 'prepared-${_nextId++}',
    );
    await fill(ledger);
  }

  Future<void> prepareSample([String language = 'en']) => prepare(
    (ledger) => ledger.store.insertAll([
      for (final r in sampleRecords(today, language))
        (value: r, deleted: false),
    ]),
  );

  /// Base currency, categories, and the accounts Cash and Card in UAH.
  Future<void> prepareEmpty() => prepare((ledger) async {
    ok(await ledger.settings.setUp(uah, 'en'));
    ok(await ledger.accounts.save(testAccount('cash', name: 'Cash')));
    ok(
      await ledger.accounts.save(
        domain.Account(
          id: 'card',
          name: 'Card',
          type: domain.AccountType.card,
          currency: uah,
        ),
      ),
    );
    ok(await ledger.accounts.reorder(['cash', 'card']));
  });

  Widget build() => ProviderScope(
    retry: (_, _) => null,
    overrides: [
      databaseOpenerProvider.overrideWithValue(databases),
      preferencesStoreProvider.overrideWithValue(preferences),
      fileGatewayProvider.overrideWithValue(files),
      deviceAuthProvider.overrideWithValue(auth),
      screenPrivacyProvider.overrideWithValue(privacy),
      remindersProvider.overrideWithValue(reminders),
      accountServiceProvider.overrideWithValue(account),
      clockProvider.overrideWithValue(() => now),
      backgroundProvider.overrideWithValue(<M, R>(task, message) async {
        await backgroundWork;
        return task(message);
      }),
      idGeneratorProvider.overrideWithValue(() => 'test-${_nextId++}'),
    ],
    child: const PennyleafApp(),
  );
}

extension PumpApp on WidgetTester {
  Future<void> start(TestApp app) async {
    await pumpWidget(app.build());
    await pumpAndSettle();
    // Stops timers such as the one for midnight before the test ends.
    addTearDown(() async => pumpWidget(const SizedBox()));
  }

  /// Sets the logical size of the screen.
  void useScreen(Size size, {double textScale = 1}) {
    view.devicePixelRatio = 2;
    view.physicalSize = size * 2;
    platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearAllTestValues);
  }

  ProviderContainer get scope =>
      ProviderScope.containerOf(element(find.byType(PennyleafApp)));

  /// Opens a path the way a link does.
  Future<void> open(String path) async {
    scope.read(routerProvider).go(path);
    await pumpAndSettle();
  }

  Future<void> push(String path) async {
    unawaited(scope.read(routerProvider).push(path));
    await pumpAndSettle();
  }

  Future<void> tapText(String text) => tapOn(find.text(text));

  Future<void> tapOn(Finder finder) async {
    await reveal(finder);
    final target = finder.last;
    // Only when needed: inside tabs it would also scroll to the next tab.
    if (target.hitTestable().evaluate().isEmpty) {
      await ensureVisible(target);
      await pumpAndSettle();
    }
    await tap(target);
    await pumpAndSettle();
  }

  /// Scrolls until a lazily built list has created the widget.
  Future<void> reveal(Finder finder) async {
    if (finder.evaluate().isNotEmpty) return;
    final lists = find.byWidgetPredicate(
      (w) =>
          w is Scrollable &&
          axisDirectionToAxis(w.axisDirection) == Axis.vertical,
    );
    for (var i = lists.evaluate().length - 1; i >= 0; i--) {
      // Back to the top, then down through the whole list.
      await drag(lists.at(i), const Offset(0, 9000), warnIfMissed: false);
      await pumpAndSettle();
      if (finder.evaluate().isNotEmpty) return;
      for (var step = 0; step < 60; step++) {
        await drag(lists.at(i), const Offset(0, -250), warnIfMissed: false);
        await pumpAndSettle();
        if (finder.evaluate().isNotEmpty) return;
      }
    }
  }

  Future<void> tapTooltip(String text) => tapOn(find.byTooltip(text));

  /// Types on the amount keypad. Use `<` for backspace.
  Future<void> typeAmount(String keys) async {
    for (final key in keys.split('')) {
      final pad = find.byType(AmountKeypad);
      await tap(
        find.descendant(
          of: pad,
          matching: key == '<'
              ? find.byIcon(Icons.backspace_outlined)
              : find.text(key == '-' ? '\u2212' : key),
        ),
      );
      await pump();
    }
    await pumpAndSettle();
  }

  Future<void> enterField(String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await reveal(field);
    await ensureVisible(field.first);
    await enterText(field.first, text);
    await pumpAndSettle();
  }

  Map<String, domain.Category> get categories =>
      scope.read(categoriesProvider).requireValue;

  Ledger get ledger => scope.read(ledgerProvider);
}

/// Real fonts, so that layouts and pictures show real text widths.
///
/// The Roboto that comes with Flutter has no hryvnia sign. [segoe] uses a
/// Windows font instead, for pictures that people look at.
Future<void> loadFonts({bool segoe = false}) async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final fonts = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f.contains('/') ? f : '$fonts/$f');
      loader.addFont(file.readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }

  await load('Roboto', [
    if (segoe) ...[
      'C:/Windows/Fonts/segoeui.ttf',
      'C:/Windows/Fonts/seguisb.ttf',
      'C:/Windows/Fonts/segoeuib.ttf',
    ] else ...[
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
    ],
  ]);
  await load('MaterialIcons', ['materialicons-regular.otf']);
}
