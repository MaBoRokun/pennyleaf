import 'database.dart';

/// Why the database cannot be used. The app shows a recovery screen and leaves
/// the files alone until the user decides.
enum DatabaseProblem { keyLost, unreadable }

final class DatabaseUnavailable implements Exception {
  const DatabaseUnavailable(this.problem);
  final DatabaseProblem problem;
}

/// Opens databases by name. Phones use encrypted files, the web demo uses
/// browser storage, and tests use memory.
abstract interface class DatabaseOpener {
  Future<AppDatabase> open(String name);

  /// Moves unreadable files out of the way for a fresh start.
  Future<void> setAside(DateTime now);

  Future<void> delete(String name);
}
