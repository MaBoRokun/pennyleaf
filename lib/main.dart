import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'app/sync_controller.dart';
import 'data/open_database.dart';
import 'data/platform/device_platform.dart';
import 'data/preferences.dart';
import 'data/sync/supabase_account.dart';
import 'data/sync/sync_config.dart';

/// The phone app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferencesStore.open();
  const keys = SecureKeyStore();
  final config = SyncConfig.fromEnvironment();
  final account = config == null
      ? null
      : await SupabaseAccount.open(config, keys);
  runApp(
    ProviderScope(
      // Riverpod repeats failed providers by default. Here a failure means a
      // missing key or a bug, and repeating would only hide it.
      retry: (_, _) => null,
      overrides: [
        databaseOpenerProvider.overrideWithValue(DatabaseFiles(keys: keys)),
        preferencesStoreProvider.overrideWithValue(preferences),
        fileGatewayProvider.overrideWithValue(const DeviceFiles()),
        deviceAuthProvider.overrideWithValue(LocalDeviceAuth()),
        screenPrivacyProvider.overrideWithValue(const DeviceScreenPrivacy()),
        accountServiceProvider.overrideWithValue(account),
        remindersProvider.overrideWithValue(DeviceReminders()),
      ],
      child: const PennyleafApp(),
    ),
  );
}
