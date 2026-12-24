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

final class SharedPreferencesStore implements PreferencesStore {
  SharedPreferencesStore(this._prefs);

  static Future<SharedPreferencesStore> open() async => SharedPreferencesStore(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  final SharedPreferencesWithCache _prefs;

  @override
  Preferences read() {
    const fallback = Preferences();
    return Preferences(
      theme:
          ThemeChoice.values.asNameMap()[_prefs.getString('theme')] ??
          fallback.theme,
      languageCode: _prefs.getString('language'),
      hideAmounts: _prefs.getBool('hideAmounts') ?? fallback.hideAmounts,
      lockEnabled: _prefs.getBool('lock') ?? fallback.lockEnabled,
      lockDelaySeconds: _prefs.getInt('lockDelay') ?? fallback.lockDelaySeconds,
      recurringReminders:
          _prefs.getBool('recurringReminders') ?? fallback.recurringReminders,
      budgetReminders:
          _prefs.getBool('budgetReminders') ?? fallback.budgetReminders,
      session:
          SessionKind.values.asNameMap()[_prefs.getString('session')] ??
          fallback.session,
      accountUserId: _prefs.getString('account'),
      sentAlerts: _prefs.getStringList('sentAlerts') ?? fallback.sentAlerts,
    );
  }

  @override
  Future<void> write(Preferences p) async {
    await _prefs.setString('theme', p.theme.name);
    await _setOrRemove('language', p.languageCode);
    await _prefs.setBool('hideAmounts', p.hideAmounts);
    await _prefs.setBool('lock', p.lockEnabled);
    await _prefs.setInt('lockDelay', p.lockDelaySeconds);
    await _prefs.setBool('recurringReminders', p.recurringReminders);
    await _prefs.setBool('budgetReminders', p.budgetReminders);
    await _prefs.setString('session', p.session.name);
    await _setOrRemove('account', p.accountUserId);
    await _prefs.setStringList('sentAlerts', p.sentAlerts);
  }

  Future<void> _setOrRemove(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
