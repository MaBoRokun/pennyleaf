import 'sync_server.dart';

typedef AccountUser = ({String id, String email});

enum AccountProblem {
  wrongCredentials,
  emailTaken,
  weakPassword,
  invalidEmail,
  notConfirmed,
  tooManyRequests,
  offline,
  failed,
}

enum AccountEvent { signedOut, passwordRecovery }

/// Sign-in and account management. Methods return null after success.
abstract interface class AccountService {
  AccountUser? get user;
  SyncServer get server;
  Stream<AccountEvent> get events;

  Future<AccountProblem?> signIn(String email, String password);

  /// After success [user] is null if the email has to be confirmed first.
  Future<AccountProblem?> signUp(String email, String password);

  Future<AccountProblem?> requestPasswordReset(String email);
  Future<AccountProblem?> changePassword(String password);

  /// Ends the session on this device, also without a connection.
  Future<void> signOut();

  /// Deletes the account and all of its data on the server.
  Future<AccountProblem?> deleteAccount();
}
