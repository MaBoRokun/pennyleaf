import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps the layers apart. The rules are explained in docs/ARCHITECTURE.md.
void main() {
  final imports = <String, List<String>>{
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        file.path.replaceAll(r'\', '/'): [
          for (final match in RegExp(
            r"^(?:import|export) '([^']+)'",
            multiLine: true,
          ).allMatches(file.readAsStringSync()))
            _resolve(file.path.replaceAll(r'\', '/'), match[1]!),
        ],
  };

  void forbid(String from, String description, bool Function(String) bad) {
    test('$from does not import $description', () {
      final violations = [
        for (final MapEntry(key: path, value: targets) in imports.entries)
          if (path.startsWith(from))
            for (final target in targets)
              if (bad(target)) '$path -> $target',
      ];
      expect(violations, isEmpty);
    });
  }

  forbid(
    'lib/domain/',
    'anything but Dart and itself',
    (t) => !t.startsWith('dart:core') && !t.startsWith('lib/domain/'),
  );
  forbid(
    'lib/features/',
    'the database or the server library',
    (t) =>
        t.startsWith('package:drift') ||
        t.startsWith('package:supabase') ||
        t.startsWith('package:sqlite3') ||
        t == 'lib/data/database.dart',
  );
  forbid(
    'lib/ui/',
    'features or data',
    (t) => t.startsWith('lib/features/') || t.startsWith('lib/data/'),
  );
  forbid(
    'lib/data/',
    'features or widgets',
    (t) => t.startsWith('lib/features/') || t.startsWith('lib/ui/'),
  );
  forbid(
    'lib/',
    'the Material library that left the SDK',
    (t) =>
        t == 'package:flutter/material.dart' ||
        t == 'package:flutter/cupertino.dart',
  );

  test('features use each other only through their public file', () {
    final violations = [
      for (final MapEntry(key: path, value: targets) in imports.entries)
        if (path.startsWith('lib/features/'))
          for (final target in targets)
            if (target.startsWith('lib/features/'))
              if (path.split('/')[2] case final own)
                if (target.split('/')[2] != own &&
                    target.split('/').last != '${target.split('/')[2]}.dart')
                  '$path -> $target',
    ];
    expect(violations, isEmpty);
  });
}

String _resolve(String from, String target) => target.contains(':')
    ? target.replaceFirst('package:pennyleaf/', 'lib/')
    : Uri.parse(from).resolve(target).path;
