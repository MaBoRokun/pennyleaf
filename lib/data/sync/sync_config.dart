import 'package:flutter/foundation.dart';

/// Address of the owner's Supabase project, given at build time:
///
/// ```sh
/// flutter build apk --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
/// ```
///
/// Without both values the app has no sync and does not mention it.
final class SyncConfig {
  const SyncConfig._(this.url, this.publishableKey);

  final Uri url;
  final String publishableKey;

  /// Where links in emails lead back to. The server allows only this one.
  static const redirect = 'io.github.maborokun.pennyleaf://auth';

  static SyncConfig? fromEnvironment() => parse(
    url: const String.fromEnvironment('SUPABASE_URL'),
    key: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    isDebug: kDebugMode,
  );

  /// Null when nothing is configured. A wrong value throws, so that it is
  /// noticed at the first start and not by a user.
  static SyncConfig? parse({
    required String url,
    required String key,
    required bool isDebug,
  }) {
    if (url.isEmpty && key.isEmpty) return null;
    final uri = Uri.tryParse(url);
    // The Android emulator reaches the computer it runs on at 10.0.2.2.
    const local = {'localhost', '127.0.0.1', '10.0.2.2'};
    final secure =
        uri != null &&
        (uri.scheme == 'https' ||
            (isDebug && uri.scheme == 'http' && local.contains(uri.host)));
    if (!secure) {
      throw ArgumentError('SUPABASE_URL must be an https address');
    }
    if (key.isEmpty || key.startsWith('sb_secret_')) {
      throw ArgumentError('SUPABASE_PUBLISHABLE_KEY must be the public key');
    }
    return SyncConfig._(uri, key);
  }
}
