import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/preferences.dart';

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
