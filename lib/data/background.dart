import 'dart:async';

import 'package:flutter/foundation.dart' show compute;

/// Runs a pure function away from the UI isolate. The web has no isolates, so
/// there `compute` runs it in place. Widget tests replace it, because their
/// fake clock does not wait for a real isolate.
typedef Background = Future<R> Function<M, R>(
  FutureOr<R> Function(M message) task,
  M message,
);

Future<R> runInBackground<M, R>(
  FutureOr<R> Function(M message) task,
  M message,
) => compute(task, message);
