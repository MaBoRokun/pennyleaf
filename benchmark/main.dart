import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  await _until(() => _find<TransactionTile>().isNotEmpty);
  _report('start', {'mainToEntriesMs': sinceMain.elapsedMilliseconds});
  await Future<void>.delayed(const Duration(seconds: 3));

  final router = container.read(routerProvider)..go('/transactions');
  await _until(() => _find<TransactionsScreen>().isNotEmpty);
  await Future<void>.delayed(const Duration(seconds: 2));
  frames.clear();
  final view = PlatformDispatcher.instance.views.first;
  final center = (view.physicalSize / view.devicePixelRatio).center(
    Offset.zero,
  );
  for (var i = 0; i < 12; i++) {
    await _fling(center);
    await Future<void>.delayed(const Duration(milliseconds: 900));
  }
  _report('scroll', _summary(frames));

  for (final span in ['Month', 'Year']) {
    final watch = Stopwatch()..start();
    if (span == 'Month') {
      router.go('/reports');
      await _until(() => _find<DonutChart>().isNotEmpty);
    } else {
      final before = _find<DonutChart>().first.widget;
      frames.clear();
      final year = _find<Text>().firstWhere(
        (e) => (e.widget as Text).data == 'Year',
      );
      final box = year.renderObject! as RenderBox;
      await _tap(box.localToGlobal(box.size.center(Offset.zero)));
      await _until(() => _find<DonutChart>().first.widget != before);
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

/// Elements with a widget of type [W] on the visible route.
List<Element> _find<W extends Widget>() {
  final found = <Element>[];
  void visit(Element element) {
    if (element.widget is W) found.add(element);
    element.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

int _pointer = 100;

void _send(PointerEvent event) =>
    GestureBinding.instance.handlePointerEvent(event);

Future<void> _tap(Offset at) async {
  final pointer = _pointer++;
  _send(PointerDownEvent(pointer: pointer, position: at));
  await Future<void>.delayed(const Duration(milliseconds: 40));
  _send(PointerUpEvent(pointer: pointer, position: at));
}

/// A quick swipe upwards: 400 pixels in 100 ms.
Future<void> _fling(Offset from) async {
  final pointer = _pointer++;
  final watch = Stopwatch()..start();
  var last = from;
  _send(PointerDownEvent(pointer: pointer, position: from));
  while (watch.elapsedMilliseconds < 100) {
    await Future<void>.delayed(const Duration(milliseconds: 8));
    final next = from - Offset(0, 4.0 * watch.elapsedMilliseconds);
    _send(
      PointerMoveEvent(
        pointer: pointer,
        position: next,
        delta: next - last,
        timeStamp: watch.elapsed,
      ),
    );
    last = next;
  }
  _send(
    PointerUpEvent(pointer: pointer, position: last, timeStamp: watch.elapsed),
  );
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
