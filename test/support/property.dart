import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

/// Runs [body] with many seeded random generators. A failure names the seed,
/// so `forAll(..., seed: n, runs: 1)` reproduces it.
void forAll(
  String description,
  void Function(Random random) body, {
  int runs = 300,
  int seed = 1,
}) {
  test(description, () {
    for (var s = seed; s < seed + runs; s++) {
      try {
        body(Random(s));
      } catch (_) {
        printOnFailure('Failing seed: $s');
        rethrow;
      }
    }
  });
}

Random seededRandom(int seed) {
  printOnFailure('Seed: $seed');
  return Random(seed);
}

/// Inclusive on both ends, and safe above the 2^32 limit of [Random.nextInt].
int randomBetween(Random random, int min, int max) {
  final span = max - min + 1;
  final value = random.nextInt(1 << 30) * (1 << 20) + random.nextInt(1 << 20);
  return min + value % span;
}
