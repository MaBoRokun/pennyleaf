import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'data/open_database.dart';
import 'data/platform/device_platform.dart';
import 'data/preferences.dart';

/// The phone app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferencesStore.open();
  runApp(
    ProviderScope(
      // Riverpod repeats failed providers by default. Here a failure means a
      // missing key or a bug, and repeating would only hide it.
      retry: (_, _) => null,
      overrides: [
        databaseOpenerProvider.overrideWithValue(
          DatabaseFiles(keys: const SecureKeyStore()),
        ),
        preferencesStoreProvider.overrideWithValue(preferences),
        fileGatewayProvider.overrideWithValue(const DeviceFiles()),
        deviceAuthProvider.overrideWithValue(LocalDeviceAuth()),
        screenPrivacyProvider.overrideWithValue(const DeviceScreenPrivacy()),
        remindersProvider.overrideWithValue(DeviceReminders()),
      ],
      child: const PennyleafApp(),
    ),
  );
}
