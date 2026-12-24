import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/l10n/l10n.dart';
import 'package:pennyleaf/ui/widgets.dart';

import '../support/app.dart';
import '../support/screens.dart';

void main() {
  setUpAll(loadFonts);

  for (final (size, scale, language) in [
    (const Size(320, 568), 1.0, 'uk'),
    (const Size(360, 640), 2.0, 'uk'),
    (const Size(360, 640), 2.0, 'en'),
    (const Size(844, 390), 1.0, 'en'),
    (const Size(844, 390), 2.0, 'uk'),
    (const Size(820, 1180), 1.3, 'uk'),
  ]) {
    testWidgets(
      'nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, '
      '${(scale * 100).toInt()}%, $language',
      (tester) async {
        tester.useScreen(size, textScale: scale);
        final app = TestApp(preferences: Preferences(languageCode: language));
        await app.prepareSample(language);
        await tester.start(app);
        for (final MapEntry(key: name, value: path) in screens.entries) {
          await tester.open(path);
          expect(tester.takeException(), isNull, reason: name);
          final lists = find.byWidgetPredicate(
            (w) =>
                w is Scrollable &&
                axisDirectionToAxis(w.axisDirection) == Axis.vertical,
          );
          // Parts of a list below the fold are only laid out when shown.
          if (lists.evaluate().isNotEmpty) {
            for (var i = 0; i < 12; i++) {
              await tester.drag(
                lists.last,
                Offset(0, -size.height * 0.7),
                warnIfMissed: false,
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: '$name, scrolled');
            }
          }
        }
      },
    );
  }

  for (final language in ['uk', 'en']) {
    testWidgets('large text is not cut, $language', (tester) async {
      tester.useScreen(const Size(360, 640), textScale: 2);
      final l10n = lookupAppLocalizations(Locale(language));
      final app = TestApp(preferences: Preferences(languageCode: language));
      await app.prepareSample(language);
      app.files.toPick = utf8.encode(
        'Date,Amount,Payee,Account\n03/04/2026,-12.50,Bakery,Bank\n',
      );
      await tester.start(app);

      /// Rows of a list are summaries. Their full text is one tap away.
      Iterable<String> cut() => find
          .byType(RichText)
          .evaluate()
          .where((e) => e.findAncestorWidgetOfExactType<AmountRow>() == null)
          .map((e) => e.renderObject)
          .whereType<RenderParagraph>()
          .where((p) => p.hasSize && p.didExceedMaxLines)
          .map((p) => p.text.toPlainText());

      for (final MapEntry(key: name, value: path) in screens.entries) {
        await tester.open(path);
        expect(cut(), isEmpty, reason: name);
      }
      await tester.tapText(l10n.importChoose);
      expect(cut(), isEmpty, reason: 'import mapping');
      await tester.open('/transactions');
      await tester.tapTooltip(l10n.filters);
      expect(cut(), isEmpty, reason: 'filters');
      await tester.open('/settings/backup');
      await tester.tapText(l10n.backupCreate);
      expect(cut(), isEmpty, reason: 'password');
      await tester.tapText(l10n.cancel);
      await tester.push('/transaction/new');
      await tester.typeAmount('100');
      await tester.tapText(l10n.split);
      expect(cut(), isEmpty, reason: 'split');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('nothing ends below the system navigation bar', (tester) async {
    tester.useScreen(const Size(400, 900));
    tester.view.padding = const FakeViewPadding(bottom: 96);
    tester.view.viewPadding = const FakeViewPadding(bottom: 96);
    final app = TestApp();
    await app.prepareSample();
    await tester.start(app);
    for (final MapEntry(key: name, value: path) in screens.entries) {
      await tester.open(path);
      final lists = find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            axisDirectionToAxis(w.axisDirection) == Axis.vertical,
      );
      for (var i = 0; i < lists.evaluate().length; i++) {
        final bottom = tester.getRect(lists.at(i)).bottom;
        expect(bottom, lessThanOrEqualTo(900 - 48), reason: name);
      }
    }
  });

  testWidgets('reduced motion shows final values at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = TestApp();
    await app.prepareSample();
    await tester.start(app);
    await tester.open('/reports');
    await tester.tapTooltip('Previous period');
    expect(tester.hasRunningAnimations, isFalse);
  });
}
