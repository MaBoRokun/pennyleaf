import 'dart:typed_data';

/// Seams to the operating system. The web demo and tests replace them.

abstract interface class FileGateway {
  /// The chosen file's bytes, or null when the user cancelled.
  Future<Uint8List?> pick();

  /// False when the user cancelled.
  Future<bool> save(String name, Uint8List bytes, String mimeType);

  Future<void> share(String name, Uint8List bytes, String mimeType);
}

enum AuthOutcome {
  success,
  cancelled,

  /// Too many attempts. The system blocks biometrics for a while.
  lockedOut,

  /// The device has no PIN, pattern, password or biometrics.
  noCredentials,
  unavailable,
}

abstract interface class DeviceAuth {
  Future<bool> canAuthenticate();
  Future<AuthOutcome> authenticate(String reason);
}

/// Hides the app's content in the system's app switcher.
abstract interface class ScreenPrivacy {
  Future<void> setHidden({required bool hidden});
}

/// A notification with final text. [at] is null for "now".
typedef Reminder = ({int id, DateTime? at, String title, String body});

abstract interface class Reminders {
  /// Shows the system question if it was never answered. Returns whether
  /// notifications may be shown.
  Future<bool> requestPermission();

  Future<bool> isAllowed();

  Future<void> show(Reminder reminder);

  /// Replaces everything that is scheduled.
  Future<void> schedule(List<Reminder> reminders);
}
