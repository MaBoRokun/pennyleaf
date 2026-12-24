import 'package:drift/wasm.dart';

/// Source of `drift_worker.js`; `tool/verify.dart` checks that it compiles.
void main() => WasmDatabase.workerMainForOpen();
