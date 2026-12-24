/// Paths of the app, so that features can link to each other without
/// importing each other.
abstract final class Routes {
  static const home = '/';
  static const transactions = '/transactions';
  static const plan = '/plan';
  static const reports = '/reports';

  static const settings = '/settings';
  static const accounts = '/accounts';
  static const newAccount = '/accounts/new';
  static const categories = '/categories';
  static const newCategory = '/categories/new';
  static const rates = '/rates';
  static const importCsv = '/settings/import';
  static const backup = '/settings/backup';
  static const sync = '/settings/sync';
  static const syncConflicts = '/settings/sync/conflicts';
  static const newPassword = '/settings/sync/password';
  static const newBudget = '/budgets/new';
  static const newRule = '/rules/new';

  static String account(String id) => '/accounts/${Uri.encodeComponent(id)}';
  static String editAccount(String id) => '${account(id)}/edit';
  static String category(String id) => '/categories/${Uri.encodeComponent(id)}';
  static String budget(String id) => '/budgets/${Uri.encodeComponent(id)}';
  static String rule(String id) => '/rules/${Uri.encodeComponent(id)}';
  static String transaction(String id) =>
      '/transaction/${Uri.encodeComponent(id)}';

  /// [copyOf] duplicates a transaction. [occurrence] edits one occurrence of a
  /// rule, given as an occurrence ID.
  static String newTransaction({
    String? accountId,
    String? copyOf,
    String? occurrence,
  }) => Uri(
    path: '/transaction/new',
    queryParameters: {
      'account': ?accountId,
      'copy': ?copyOf,
      'occurrence': ?occurrence,
    },
  ).toString();
}
