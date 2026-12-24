import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/preferences.dart';

import '../support/app.dart';
import '../support/screens.dart';

/// Checks real pixels, so it keeps the solid test font on purpose: thin glyphs
/// of a real font are blurred and would measure as lighter than their color.
void main() {
  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('contrast, targets and labels, ${theme.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.useScreen(const Size(600, 1200));
      final app = TestApp(preferences: Preferences(theme: theme));
      await app.prepareSample();
      await tester.start(app);
      for (final MapEntry(key: name, value: path) in screens.entries) {
        await tester.open(path);
        for (final guideline in [
          textContrastGuideline,
          androidTapTargetGuideline,
          labeledTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: name);
        }
      }
      semantics.dispose();
    });
  }
}
