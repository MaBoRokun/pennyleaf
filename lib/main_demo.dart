import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'data/platform/web_platform.dart';
import 'data/preferences.dart';
import 'data/web_database.dart';

/// The web demo: sample data only, without lock, reminders and sync.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferencesStore.open();
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        isDemoProvider.overrideWithValue(true),
        databaseOpenerProvider.overrideWithValue(const WebDatabases()),
        preferencesStoreProvider.overrideWithValue(preferences),
        fileGatewayProvider.overrideWithValue(const WebFiles()),
        deviceAuthProvider.overrideWithValue(const NoDeviceAuth()),
        screenPrivacyProvider.overrideWithValue(const NoScreenPrivacy()),
        remindersProvider.overrideWithValue(const NoReminders()),
      ],
      child: const PennyleafApp(),
    ),
  );
}
