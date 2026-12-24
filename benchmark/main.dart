import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show LiveWidgetController, find;
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/app/app.dart';
import 'package:pennyleaf/app/providers.dart';
import 'package:pennyleaf/app/router.dart';
import 'package:pennyleaf/data/ledger.dart';
import 'package:pennyleaf/data/open_database.dart';
import 'package:pennyleaf/data/platform/device_platform.dart';
import 'package:pennyleaf/data/platform/web_platform.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/features/transactions/transactions.dart';
import 'package:pennyleaf/ui/charts.dart';

/// Measures the real app with 50,000 entries. docs/PERFORMANCE.md has the
/// commands and results. The first start only fills the database.
Future<void> main() async {
  final sinceMain = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  const keys = SecureKeyStore();
  final files = DatabaseFiles(keys: keys);
  if (await _fill(files)) {
    _report('filled', {'ms': sinceMain.elapsedMilliseconds});
    return;
  }
  final preferences = await SharedPreferencesStore.open();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      databaseOpenerProvider.overrideWithValue(files),
      preferencesStoreProvider.overrideWithValue(preferences),
      fileGatewayProvider.overrideWithValue(const DeviceFiles()),
      deviceAuthProvider.overrideWithValue(const NoDeviceAuth()),
      screenPrivacyProvider.overrideWithValue(const NoScreenPrivacy()),
      remindersProvider.overrideWithValue(const NoReminders()),
    ],
  );
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PennyleafApp(),
    ),
  );
  final frames = <FrameTiming>[];
  SchedulerBinding.instance.addTimingsCallback(frames.addAll);

  await _until(() => find.byType(TransactionTile).evaluate().isNotEmpty);
  _report('start', {'mainToEntriesMs': sinceMain.elapsedMilliseconds});
  await Future<void>.delayed(const Duration(seconds: 3));

  final controller = LiveWidgetController(WidgetsBinding.instance);
  final router = container.read(routerProvider)..go('/transactions');
  await _until(() => find.byType(TransactionTile).evaluate().length > 8);
  await Future<void>.delayed(const Duration(seconds: 2));
  frames.clear();
  final list = find.byType(TransactionTile).evaluate().first;
  final center = (list.renderObject! as RenderBox).localToGlobal(
    const Offset(150, 300),
  );
  for (var i = 0; i < 12; i++) {
    await controller.flingFrom(center, const Offset(0, -400), 4000);
    await Future<void>.delayed(const Duration(milliseconds: 900));
  }
  _report('scroll', _summary(frames));

  for (final span in ['Month', 'Year']) {
    final watch = Stopwatch()..start();
    if (span == 'Month') {
      router.go('/reports');
      await _until(() => find.byType(DonutChart).evaluate().isNotEmpty);
    } else {
      final before = find.byType(DonutChart).evaluate().first.widget;
      frames.clear();
      await controller.tap(find.text('Year'));
      await _until(
        () => find.byType(DonutChart).evaluate().first.widget != before,
      );
    }
    _report('report$span', {'ms': watch.elapsedMilliseconds});
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  _report('reportFrames', _summary(frames));

  final ledger = container.read(ledgerProvider);
  final watch = Stopwatch()..start();
  await ledger.accounts.all();
  _report('balances', {'ms': watch.elapsedMilliseconds});
  _report('done', {});
}

Future<bool> _fill(DatabaseFiles files) async {
  final db = await files.open('local');
  final ledger = Ledger(db, clock: DateTime.now, newId: () => 'x');
  if (await ledger.settings.ledger() != null) {
    await db.close();
    return false;
  }
  final uah = Currency.of('UAH');
  await ledger.settings.setUp(uah, 'en');
  for (final id in ['cash', 'card', 'savings']) {
    await ledger.accounts.save(
      Account(id: id, name: id, type: AccountType.card, currency: uah),
    );
  }
  final random = Random(1);
  final today = CalendarDate.of(DateTime.now());
  const categories = ['groceries', 'cafes', 'taxi', 'rent', 'health', 'fun'];
  await db.transaction(() async {
    for (var chunk = 0; chunk < 100; chunk++) {
      await ledger.store.insertAll([
        for (var i = 0; i < 500; i++)
          () {
            final minor = -1 - random.nextInt(90000);
            return (
              deleted: false,
              value: Transaction(
                id: 'e$chunk-$i',
                kind: TransactionKind.expense,
                // Ten years, so about 14 entries a day.
                date: today.addDays(-random.nextInt(3650)),
                accountId: ['cash', 'card', 'savings'][random.nextInt(3)],
                minor: minor,
                splits: [
                  (categoryId: categories[random.nextInt(6)], minor: minor),
                ],
                payee: 'Shop ${random.nextInt(300)}',
                createdAt: i,
              ),
            );
          }(),
      ]);
    }
  });
  await db.close();
  return true;
}

Future<void> _until(bool Function() ready) async {
  while (!ready()) {
    await Future<void>.delayed(const Duration(milliseconds: 4));
  }
  await SchedulerBinding.instance.endOfFrame;
}

Map<String, Object> _summary(List<FrameTiming> frames) {
  int percentile(List<int> values, int p) =>
      values[(values.length - 1) * p ~/ 100];
  final build = [for (final f in frames) f.buildDuration.inMicroseconds]
    ..sort();
  final raster = [for (final f in frames) f.rasterDuration.inMicroseconds]
    ..sort();
  return {
    'frames': frames.length,
    'buildMedianUs': percentile(build, 50),
    'build90Us': percentile(build, 90),
    'build99Us': percentile(build, 99),
    'buildWorstUs': build.last,
    'buildOver16ms': build.where((v) => v > 16667).length,
    'rasterMedianUs': percentile(raster, 50),
    'raster90Us': percentile(raster, 90),
  };
}

void _report(String name, Map<String, Object> values) =>
    // ignore: avoid_print, the log is where the results are read
    print('BENCH $name ${jsonEncode(values)}');
