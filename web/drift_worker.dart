import 'package:drift/wasm.dart';

/// Source of `drift_worker.js`. Compile it again after updating drift:
/// `dart compile js -O4 --no-source-maps -o web/drift_worker.js web/drift_worker.dart`
void main() => WasmDatabase.workerMainForOpen();
