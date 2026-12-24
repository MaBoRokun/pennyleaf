import 'dart:async';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;
import 'package:supabase_flutter/supabase_flutter.dart'
    as supabase
    show LocalStorage;

import '../open_database.dart' show KeyStore;
import '../records.dart';
import 'account_service.dart';
import 'sync_config.dart';
import 'sync_server.dart';

/// Supabase behind the two interfaces that the rest of the app uses.
final class SupabaseAccount implements AccountService {
  SupabaseAccount._(this._client);

  /// Also used by the tests against a local server.
  SupabaseAccount.withClient(SupabaseClient client) : this._(client);

  static Future<SupabaseAccount> open(SyncConfig config, KeyStore keys) async {
    final instance = await Supabase.initialize(
      url: '${config.url}',
      publishableKey: config.publishableKey,
      // The log would contain addresses and tokens.
      debug: false,
      authOptions: FlutterAuthClientOptions(
        localStorage: _SecureSession(keys),
        pkceAsyncStorage: _SecureItems(keys),
        detectSessionInUriPredicate: (uri) =>
            '${uri.scheme}://${uri.host}' == SyncConfig.redirect,
      ),
    );
    return SupabaseAccount._(instance.client);
  }

  final SupabaseClient _client;

  @override
  AccountUser? get user => switch (_client.auth.currentUser) {
    final User user when _client.auth.currentSession != null => (
      id: user.id,
      email: user.email ?? '',
    ),
    _ => null,
  };

  @override
  late final SyncServer server = SupabaseSyncServer(_client);

  @override
  Stream<AccountEvent> get events => _client.auth.onAuthStateChange
      .map(
        (state) => switch (state.event) {
          AuthChangeEvent.signedOut => AccountEvent.signedOut,
          AuthChangeEvent.passwordRecovery => AccountEvent.passwordRecovery,
          _ => null,
        },
      )
      .where((event) => event != null)
      .cast<AccountEvent>()
      // Errors of the background token refresh show up in the next sync.
      .handleError((Object _) {});

  @override
  Future<AccountProblem?> signIn(String email, String password) => _guard(
    () => _client.auth.signInWithPassword(email: email, password: password),
  );

  @override
  Future<AccountProblem?> signUp(String email, String password) => _guard(
    () => _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: SyncConfig.redirect,
    ),
  );

  @override
  Future<AccountProblem?> requestPasswordReset(String email) => _guard(
    () => _client.auth.resetPasswordForEmail(
      email,
      redirectTo: SyncConfig.redirect,
    ),
  );

  @override
  Future<AccountProblem?> changePassword(String password) =>
      _guard(() => _client.auth.updateUser(UserAttributes(password: password)));

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on Exception {
      // Offline: the session on this device is removed in any case.
    }
  }

  @override
  Future<AccountProblem?> deleteAccount() async {
    final problem = await _guard(() => _client.rpc<void>('delete_account'));
    if (problem == null) await signOut();
    return problem;
  }

  static Future<AccountProblem?> _guard(Future<Object?> Function() call) async {
    try {
      await call().timeout(const Duration(seconds: 30));
      return null;
    } on AuthException catch (e) {
      if (e is AuthRetryableFetchException) return AccountProblem.offline;
      return switch (e.code) {
        'invalid_credentials' => AccountProblem.wrongCredentials,
        'user_already_exists' || 'email_exists' => AccountProblem.emailTaken,
        'weak_password' || 'same_password' => AccountProblem.weakPassword,
        'email_address_invalid' ||
        'validation_failed' => AccountProblem.invalidEmail,
        'email_not_confirmed' => AccountProblem.notConfirmed,
        'over_request_rate_limit' ||
        'over_email_send_rate_limit' => AccountProblem.tooManyRequests,
        _ => AccountProblem.failed,
      };
    } on TimeoutException {
      return AccountProblem.offline;
    } on ClientException {
      return AccountProblem.offline;
    } on Exception {
      return AccountProblem.failed;
    }
  }
}

final class SupabaseSyncServer implements SyncServer {
  SupabaseSyncServer(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Json>> push(int schema, List<Json> operations) async {
    final answer = await _call('sync_push', {
      'p_schema': schema,
      'p_operations': operations,
    });
    return (answer['results']! as List<Object?>).cast<Json>();
  }

  @override
  Future<({List<RemoteRecord> records, bool more})> pull(
    int schema,
    int after, {
    required int limit,
  }) async {
    final answer = await _call('sync_pull', {
      'p_schema': schema,
      'p_after': after,
      'p_limit': limit,
    });
    return (
      more: answer['more']! as bool,
      records: [
        for (final r in (answer['records']! as List<Object?>).cast<Json>())
          (
            type: r['type']! as String,
            id: r['id']! as String,
            revision: r['revision']! as int,
            deleted: r['deleted']! as bool,
            data: r['data']! as Json,
          ),
      ],
    );
  }

  Future<Json> _call(String function, Json arguments) async {
    if (_client.auth.currentSession == null) {
      throw const SyncException(SyncProblem.signedOut);
    }
    try {
      return await _client
          .rpc<Json>(function, params: arguments)
          .timeout(const Duration(seconds: 60));
    } on PostgrestException catch (e) {
      throw SyncException(switch ((e.message, e.code)) {
        ('update_app', _) => SyncProblem.updateApp,
        ('update_server', _) => SyncProblem.updateServer,
        // Not allowed, or a token that is missing, expired or malformed.
        (_, '42501' || '401' || 'PGRST301' || 'PGRST302' || 'PGRST303') =>
          SyncProblem.signedOut,
        _ => SyncProblem.failed,
      });
    } on AuthException catch (e) {
      throw SyncException(
        e is AuthRetryableFetchException
            ? SyncProblem.offline
            : SyncProblem.signedOut,
      );
    } on TimeoutException {
      throw const SyncException(SyncProblem.offline);
    } on ClientException {
      throw const SyncException(SyncProblem.offline);
    } on Exception {
      throw const SyncException(SyncProblem.failed);
    }
  }
}

/// Keeps the session in the keychain or keystore. The library's default would
/// store the tokens in plain preferences.
final class _SecureSession extends supabase.LocalStorage {
  const _SecureSession(this._keys);

  static const _name = 'supabase_session';
  final KeyStore _keys;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() async {
    try {
      return await _keys.read(_name);
    } on Exception {
      // An unreadable key means signing in again, nothing worse.
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _keys.write(_name, persistSessionString);

  @override
  Future<void> removePersistedSession() => _keys.delete(_name);
}

final class _SecureItems extends GotrueAsyncStorage {
  const _SecureItems(this._keys);

  final KeyStore _keys;

  @override
  Future<String?> getItem({required String key}) => _keys.read(key);

  @override
  Future<void> setItem({required String key, required String value}) =>
      _keys.write(key, value);

  @override
  Future<void> removeItem({required String key}) => _keys.delete(key);
}
