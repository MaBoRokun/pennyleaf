import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum ThemeChoice { system, light, dark }

/// Which database the app shows.
enum SessionKind { local, sample, account }

/// Choices that belong to this device and not to the financial data. They are
/// needed before the database opens, and none of them is confidential.
final class Preferences {
  const Preferences({
    this.theme = ThemeChoice.system,
    this.languageCode,
    this.hideAmounts = false,
    this.lockEnabled = false,
    this.lockDelaySeconds = 60,
    this.recurringReminders = false,
    this.budgetReminders = false,
    this.session = SessionKind.local,
    this.accountUserId,
    this.sentAlerts = const [],
  });

  final ThemeChoice theme;

  /// Null follows the system language.
  final String? languageCode;
  final bool hideAmounts;
  final bool lockEnabled;
  final int lockDelaySeconds;
  final bool recurringReminders;
  final bool budgetReminders;
  final SessionKind session;
  final String? accountUserId;

  /// Budget alerts already shown, so each threshold notifies once.
  final List<String> sentAlerts;

  Preferences copyWith({
    ThemeChoice? theme,
    String? Function()? languageCode,
    bool? hideAmounts,
    bool? lockEnabled,
    int? lockDelaySeconds,
    bool? recurringReminders,
    bool? budgetReminders,
    SessionKind? session,
    String? Function()? accountUserId,
    List<String>? sentAlerts,
  }) => Preferences(
    theme: theme ?? this.theme,
    languageCode: languageCode == null ? this.languageCode : languageCode(),
    hideAmounts: hideAmounts ?? this.hideAmounts,
    lockEnabled: lockEnabled ?? this.lockEnabled,
    lockDelaySeconds: lockDelaySeconds ?? this.lockDelaySeconds,
    recurringReminders: recurringReminders ?? this.recurringReminders,
    budgetReminders: budgetReminders ?? this.budgetReminders,
    session: session ?? this.session,
    accountUserId: accountUserId == null ? this.accountUserId : accountUserId(),
    sentAlerts: sentAlerts ?? this.sentAlerts,
  );
}

abstract interface class PreferencesStore {
  Preferences read();
  Future<void> write(Preferences value);
}

/// Keeps everything in one value, so that the end of the process never leaves
/// half of a change behind.
final class SharedPreferencesStore implements PreferencesStore {
  SharedPreferencesStore(this._prefs);

  static Future<SharedPreferencesStore> open() async => SharedPreferencesStore(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  static const _key = 'preferences';

  final SharedPreferencesWithCache _prefs;

  @override
  Preferences read() {
    const fallback = Preferences();
    final stored = _prefs.getString(_key);
    if (stored == null) return fallback;
    final json = jsonDecode(stored) as Map<String, Object?>;
    return Preferences(
      theme: ThemeChoice.values.asNameMap()[json['theme']] ?? fallback.theme,
      languageCode: json['language'] as String?,
      hideAmounts: json['hideAmounts']! as bool,
      lockEnabled: json['lock']! as bool,
      lockDelaySeconds: json['lockDelay']! as int,
      recurringReminders: json['recurringReminders']! as bool,
      budgetReminders: json['budgetReminders']! as bool,
      session:
          SessionKind.values.asNameMap()[json['session']] ?? fallback.session,
      accountUserId: json['account'] as String?,
      sentAlerts: (json['sentAlerts']! as List<Object?>).cast<String>(),
    );
  }

  @override
  Future<void> write(Preferences p) => _prefs.setString(
    _key,
    jsonEncode({
      'theme': p.theme.name,
      'language': p.languageCode,
      'hideAmounts': p.hideAmounts,
      'lock': p.lockEnabled,
      'lockDelay': p.lockDelaySeconds,
      'recurringReminders': p.recurringReminders,
      'budgetReminders': p.budgetReminders,
      'session': p.session.name,
      'account': p.accountUserId,
      'sentAlerts': p.sentAlerts,
    }),
  );
}
