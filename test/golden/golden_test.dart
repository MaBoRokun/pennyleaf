import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sample_data.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/l10n/l10n.dart';
import 'package:pennyleaf/ui/charts.dart';
import 'package:pennyleaf/ui/theme.dart';
import 'package:pennyleaf/ui/widgets.dart';

import '../support/app.dart';

/// `flutter test test/golden --update-goldens` makes new pictures. Look at
/// every changed one before committing it.
void main() {
  setUpAll(loadFonts);

  Future<void> compare(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('images/$name.png'),
  );

  for (final brightness in Brightness.values) {
    final theme = brightness.name;

    Future<void> show(WidgetTester tester, Widget child, Size size) async {
      tester.useScreen(size);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(brightness),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: child),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('design system, $theme', (tester) async {
      final eur = Currency.of('EUR');
      await show(
        tester,
        Builder(
          builder: (context) => ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.m),
            children: [
              SectionHeader('Section', action: 'Action', onAction: () {}),
              for (var i = 0; i < 10; i += 3)
                AmountRow(
                  leading: IconBadge(icon: 'basket', color: i),
                  title: 'Title of a row',
                  subtitle: 'Something that explains the row',
                  trailing: AmountText(
                    Money(i.isEven ? -123456 : 500, eur),
                    signed: true,
                  ),
                ),
              Panel(
                child: Column(
                  children: [
                    for (final (value, color) in [
                      (0.4, Theme.of(context).colorScheme.primary),
                      (0.9, Tokens.of(context).warning),
                      (1.2, Tokens.of(context).danger),
                    ])
                      Padding(
                        padding: const EdgeInsets.all(Space.s),
                        child: PaceMeter(
                          value: value,
                          elapsed: 0.6,
                          color: color,
                        ),
                      ),
                  ],
                ),
              ),
              AmountPrivacy(
                hidden: true,
                child: AmountRow(
                  title: 'Hidden amount',
                  trailing: AmountText(Money(1, eur)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Space.m),
                child: ChoiceBar(
                  choices: const {1: 'One', 2: 'Two', 3: 'Three'},
                  selected: 2,
                  onSelected: (_) {},
                ),
              ),
              const EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Nothing here yet',
                message: 'This says what to do about it.',
                action: 'Do it',
              ),
            ],
          ),
        ),
        const Size(400, 900),
      );
      await compare(tester, 'design_system_$theme');
    });

    testWidgets('charts, $theme', (tester) async {
      await show(
        tester,
        Builder(
          builder: (context) {
            final colors = Tokens.of(context).categories;
            return Padding(
              padding: const EdgeInsets.all(Space.m),
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 200,
                    child: DonutChart(
                      summary: '',
                      slices: [
                        for (final (i, v) in [50, 25, 12, 8, 5].indexed)
                          (label: '$i', value: v, color: colors[i]),
                      ],
                      child: const Text('100'),
                    ),
                  ),
                  PairedBarChart(
                    firstColor: colors[5],
                    secondColor: colors[1],
                    axisLabel: (v) => '$v',
                    groups: [
                      for (final (i, (a, b)) in [
                        (500, 300),
                        (0, 0),
                        (450, 620),
                        (480, -90),
                      ].indexed)
                        (label: 'M$i', first: a, second: b, semantics: ''),
                    ],
                  ),
                  LineChart(
                    color: colors[0],
                    axisLabel: (v) => '$v',
                    points: [
                      for (final (i, v) in [100, 240, -80, 60, 310].indexed)
                        (label: 'M$i', value: v, semantics: ''),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        const Size(400, 700),
      );
      await compare(tester, 'charts_$theme');
    });

    for (final (screen, path) in [
      ('overview', '/'),
      ('entries', '/transactions'),
      ('plan', '/plan'),
      ('reports', '/reports'),
      ('editor', '/transaction/new'),
    ]) {
      testWidgets('$screen, $theme', (tester) async {
        tester.useScreen(const Size(400, 860));
        final app = TestApp(
          preferences: Preferences(
            theme: ThemeChoice.values.byName(theme),
            languageCode: 'en',
          ),
        );
        // The test font has no hryvnia sign, so the samples become euros.
        await app.prepare(
          (ledger) => ledger.store.insertAll([
            for (final record in sampleRecords(app.today, 'en'))
              (value: _inEuros(record), deleted: false),
          ]),
        );
        await tester.start(app);
        await tester.open(path);
        await compare(tester, '${screen}_$theme');
      });
    }
  }
}

Object _inEuros(Object record) {
  final json = jsonDecode(
    jsonEncode(recordToJson(record)).replaceAll('UAH', 'EUR'),
  );
  return recordFromJson(
    RecordType.of(record),
    recordId(record).replaceAll('UAH', 'EUR'),
    json as Json,
  );
}
