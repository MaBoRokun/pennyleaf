import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Text looks slightly different on every operating system, so golden files
/// are made and compared on Windows only. See docs/DECISIONS.md.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (!Platform.isWindows) goldenFileComparator = _SkipComparison();
  await testMain();
}

final class _SkipComparison extends GoldenFileComparator {
  bool _said = false;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    if (!_said) {
      // ignore: avoid_print, a skipped check must be visible in the log
      print('Golden comparison skipped: it runs on Windows only.');
      _said = true;
    }
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) =>
      throw UnsupportedError('Update golden files on Windows');
}
