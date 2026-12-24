// The quality gate for every commit: `dart run tool/verify.dart`.
//
// Independent checks run side by side, but results are reported in a fixed
// order. The first failure does not hide the others.
import 'dart:io';

const minDomainCoverage = 100.0;
const minProjectCoverage = 85.0;

bool _failed = false;

Future<void> main(List<String> arguments) async {
  final skipBuilds = arguments.contains('--no-builds');
  await _generatedCodeIsCurrent();

  final format = _run('Format', 'dart', [
    'format',
    '--output=none',
    '--set-exit-if-changed',
    'lib',
    'test',
    'integration_test',
    'benchmark',
    'tool',
  ]);
  final analyze = _run('Analyze', 'flutter', ['analyze', '--fatal-infos']);
  final tests = _run('Unit and widget tests', 'flutter', [
    'test',
    '--coverage',
  ]);
  _report(await format);
  _report(await analyze);
  _report(await tests);
  if ((await tests).exitCode == 0) _checkCoverage();

  if (skipBuilds) {
    stdout.writeln('SKIPPED  Android and web builds (--no-builds)');
  } else {
    await _builds();
  }
  stdout.writeln(_failed ? '\nVERIFY FAILED' : '\nVERIFY PASSED');
  exit(_failed ? 1 : 0);
}

Future<void> _builds() async {
  final web = _run('Web demo build', 'flutter', [
    'build',
    'web',
    '--release',
    '-t',
    'lib/main_demo.dart',
  ]);
  if (_androidSdk() == null) {
    stdout.writeln(
      'SKIPPED  Android build: no Android SDK found. CI must run it.',
    );
  } else {
    _report(
      await _run('Android debug build', 'flutter', ['build', 'apk', '--debug']),
    );
  }
  _report(await web);
}

String? _androidSdk() {
  final environment = Platform.environment;
  final candidates = [
    environment['ANDROID_HOME'],
    environment['ANDROID_SDK_ROOT'],
    if (environment['LOCALAPPDATA'] case final local?) '$local/Android/Sdk',
    if (environment['HOME'] case final home?) ...[
      '$home/Library/Android/sdk',
      '$home/Android/Sdk',
    ],
  ];
  for (final path in candidates.nonNulls) {
    if (Directory('$path/platforms').existsSync()) return path;
  }
  return null;
}

/// Regenerates code and compares it with what is in the working tree.
Future<void> _generatedCodeIsCurrent() async {
  final before = _generatedSources();
  final results = [
    await _run('Generate localizations', 'flutter', ['gen-l10n']),
    await _run('Generate database code', 'dart', [
      'run',
      'build_runner',
      'build',
    ]),
  ];
  results.where((r) => r.exitCode != 0).forEach(_report);
  final after = _generatedSources();
  final stale = {
    ...before.keys,
    ...after.keys,
  }.where((path) => before[path] != after[path]).toList();
  if (stale.isEmpty && results.every((r) => r.exitCode == 0)) {
    stdout.writeln('OK       Generated code is current');
  } else {
    _failed = true;
    stdout.writeln('FAILED   Generated code was stale: ${stale.join(', ')}');
  }
}

Map<String, String> _generatedSources() => {
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File && _isGenerated(file.path))
      _slashes(file.path): file.readAsStringSync().replaceAll('\r\n', '\n'),
};

String _slashes(String path) => path.replaceAll(r'\', '/');

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') || _slashes(path).contains('l10n/generated/');

void _checkCoverage() {
  final hits = <String, ({int covered, int total})>{};
  var file = '';
  for (final line in File('coverage/lcov.info').readAsLinesSync()) {
    if (line.startsWith('SF:')) file = _slashes(line.substring(3));
    if (!line.startsWith('DA:') || _isGenerated(file)) continue;
    final covered = line.split(',')[1] != '0' ? 1 : 0;
    final old = hits[file] ?? (covered: 0, total: 0);
    hits[file] = (covered: old.covered + covered, total: old.total + 1);
  }
  // Files that no test loads are missing from the report. Count their code
  // as uncovered, or forgetting to test a file would raise the percentage.
  for (final source in Directory('lib').listSync(recursive: true)) {
    final path = _slashes(source.path);
    if (source is! File || !path.endsWith('.dart') || _isGenerated(path)) {
      continue;
    }
    if (hits.keys.any((k) => k.endsWith(path))) continue;
    final code = source.readAsLinesSync().where((l) => l.contains(';')).length;
    hits[path] = (covered: 0, total: code);
  }
  _threshold('Domain coverage', minDomainCoverage, {
    for (final e in hits.entries)
      if (e.key.contains('lib/domain/')) e.key: e.value,
  });
  _threshold('Project coverage', minProjectCoverage, hits);
}

void _threshold(
  String name,
  double minimum,
  Map<String, ({int covered, int total})> files,
) {
  final covered = files.values.fold(0, (sum, f) => sum + f.covered);
  final total = files.values.fold(0, (sum, f) => sum + f.total);
  final percent = 100 * covered / total;
  final passed = percent >= minimum;
  if (!passed) _failed = true;
  stdout.writeln(
    '${passed ? 'OK    ' : 'FAILED'}   $name '
    '${percent.toStringAsFixed(1)}% of $total lines (minimum $minimum%)',
  );
  if (passed) return;
  final worst =
      files.entries.where((f) => f.value.covered < f.value.total).toList()
        ..sort(
          (a, b) => (b.value.total - b.value.covered).compareTo(
            a.value.total - a.value.covered,
          ),
        );
  for (final f in worst.take(10)) {
    stdout.writeln('           ${f.key}: ${f.value.covered}/${f.value.total}');
  }
}

typedef _Outcome = ({String name, int exitCode, String output, Duration time});

Future<_Outcome> _run(String name, String program, List<String> args) async {
  final watch = Stopwatch()..start();
  final result = await Process.run(
    program,
    args,
    // On Windows `flutter` and `dart` are batch files.
    runInShell: Platform.isWindows,
  );
  return (
    name: name,
    exitCode: result.exitCode,
    output: '${result.stdout}\n${result.stderr}',
    time: watch.elapsed,
  );
}

void _report(_Outcome outcome) {
  final ok = outcome.exitCode == 0;
  if (!ok) _failed = true;
  stdout.writeln(
    '${ok ? 'OK    ' : 'FAILED'}   ${outcome.name} (${outcome.time.inSeconds} s)',
  );
  if (ok) return;
  final lines = outcome.output.trim().split('\n');
  stdout.writeln(
    lines.skip(lines.length > 60 ? lines.length - 60 : 0).join('\n'),
  );
}
