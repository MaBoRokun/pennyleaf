import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database_opener.dart';
import '../data/preferences.dart';
import '../data/sync/account_service.dart';
import '../features/lock/lock.dart';
import '../features/onboarding/onboarding.dart';
import '../l10n/l10n.dart';
import '../ui/brand.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'providers.dart';
import 'reminder_service.dart';
import 'router.dart';
import 'routes.dart';
import 'sync_controller.dart';

class PennyleafApp extends ConsumerWidget {
  const PennyleafApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: switch (preferences.theme) {
        ThemeChoice.system => ThemeMode.system,
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark => ThemeMode.dark,
      },
      locale: switch (preferences.languageCode) {
        final String code => Locale(code),
        null => null,
      },
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => AnnotatedRegion(
        value: _systemBars(Theme.of(context)),
        child: AmountPrivacy(
          hidden: preferences.hideAmounts,
          child: LockGate(child: _DataGate(child: child!)),
        ),
      ),
    );
  }
}

/// Status and navigation bar in the colors of the app.
SystemUiOverlayStyle _systemBars(ThemeData theme) {
  final icons = theme.brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    // iOS names the brightness of the background instead.
    statusBarBrightness: theme.brightness,
    systemNavigationBarColor: theme.colorScheme.surfaceContainerLow,
    systemNavigationBarIconBrightness: icons,
  );
}

/// Shows the app only when its database is open and set up.
class _DataGate extends ConsumerWidget {
  const _DataGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.isLoading) return const _Waiting();
    if (session.hasError) {
      // Only in debug builds, because a message could contain user data.
      assert(() {
        debugPrint('Opening failed: ${session.error}\n${session.stackTrace}');
        return true;
      }());
      final problem = switch (session.error) {
        DatabaseUnavailable(:final problem) => problem,
        _ => DatabaseProblem.unreadable,
      };
      return _WithDialogs(child: RecoveryScreen(problem: problem));
    }
    final settings = ref.watch(ledgerSettingsProvider);
    if (!settings.hasValue) return const _Waiting();
    if (settings.value == null) {
      // A new device of an existing account: the settings are on their way.
      if (ref.watch(syncProvider) is SyncRunning) {
        return _Waiting(
          children: [Text(context.l10n.syncFirst, textAlign: TextAlign.center)],
        );
      }
      return const _WithDialogs(child: WelcomeScreen());
    }
    return ReminderService(child: _AccountEvents(child: child));
  }
}

/// A scaffold, so that a message from work that continues in the background
/// has a place to appear.
class _Waiting extends StatelessWidget {
  const _Waiting({this.children = const []});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: BrandScreen(children: children));
}

/// Keeps sync alive and reacts to links from emails.
class _AccountEvents extends ConsumerStatefulWidget {
  const _AccountEvents({required this.child});

  final Widget child;

  @override
  ConsumerState<_AccountEvents> createState() => _AccountEventsState();
}

class _AccountEventsState extends ConsumerState<_AccountEvents> {
  StreamSubscription<AccountEvent>? _events;

  @override
  void initState() {
    super.initState();
    _events = ref.read(accountServiceProvider)?.events.listen((event) {
      if (event == AccountEvent.passwordRecovery) {
        ref.read(routerProvider).go(Routes.newPassword);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Watching keeps the controller running. The child does not rebuild.
    ref.watch(syncProvider);
    return widget.child;
  }
}

/// These screens replace the router, so they bring their own navigator.
class _WithDialogs extends StatelessWidget {
  const _WithDialogs({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
    child: Navigator(
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => child),
    ),
  );
}
