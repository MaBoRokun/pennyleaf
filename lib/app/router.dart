import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/accounts/accounts.dart';
import '../features/budgets/budgets.dart';
import '../features/categories/categories.dart';
import '../features/files/files.dart';
import '../features/home/home.dart';
import '../features/reports/reports.dart';
import '../features/settings/settings.dart';
import '../features/sync/sync.dart';
import '../features/transactions/transactions.dart';
import '../l10n/l10n.dart';
import 'filter_query.dart';
import 'routes.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});

GoRouter createRouter({String initialLocation = Routes.home}) => GoRouter(
  initialLocation: initialLocation,
  // An unknown link opens the overview instead of an error page.
  onException: (_, state, router) => router.go(Routes.home),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(shell: shell),
      branches: [
        for (final (path, screen) in [
          (Routes.home, const HomeScreen()),
          (Routes.transactions, const TransactionsScreen()),
          (Routes.plan, const PlanScreen()),
          (Routes.reports, const ReportsScreen()),
        ])
          StatefulShellBranch(
            routes: [GoRoute(path: path, builder: (_, _) => screen)],
          ),
      ],
    ),
    GoRoute(
      path: '/transactions/filtered',
      builder: (context, state) => TransactionsScreen(
        // A new link has to replace the filter of the old screen.
        key: ValueKey(state.uri),
        initial: filterFromQuery(state.uri.queryParametersAll),
        title:
            state.uri.queryParameters['title'] ?? context.l10n.navTransactions,
      ),
    ),
    GoRoute(
      path: '/transaction/new',
      builder: (_, state) {
        final query = state.uri.queryParameters;
        return EditorScreen(
          args: EditorArgs(
            accountId: query['account'],
            copyOf: query['copy'],
            occurrence: query['occurrence'],
          ),
        );
      },
    ),
    GoRoute(
      path: '/transaction/:id',
      builder: (_, state) => EditorScreen(
        args: EditorArgs(transactionId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: Routes.newRule,
      builder: (_, _) => const EditorScreen(args: EditorArgs(isRule: true)),
    ),
    GoRoute(
      path: '/rules/:id',
      builder: (_, state) => EditorScreen(
        args: EditorArgs(isRule: true, ruleId: state.pathParameters['id']),
      ),
    ),
    GoRoute(path: Routes.accounts, builder: (_, _) => const AccountsScreen()),
    GoRoute(
      path: Routes.newAccount,
      builder: (_, _) => const AccountEditScreen(),
    ),
    GoRoute(
      path: '/accounts/:id',
      builder: (_, state) => AccountScreen(id: state.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'edit',
          builder: (_, state) =>
              AccountEditScreen(id: state.pathParameters['id']),
        ),
      ],
    ),
    GoRoute(
      path: Routes.categories,
      builder: (_, _) => const CategoriesScreen(),
    ),
    GoRoute(
      path: Routes.newCategory,
      builder: (_, _) => const CategoryEditScreen(),
    ),
    GoRoute(
      path: '/categories/:id',
      builder: (_, state) => CategoryEditScreen(id: state.pathParameters['id']),
    ),
    GoRoute(
      path: Routes.newBudget,
      builder: (_, _) => const BudgetEditScreen(),
    ),
    GoRoute(
      path: '/budgets/:id',
      builder: (_, state) => BudgetEditScreen(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.rates, builder: (_, _) => const RatesScreen()),
    GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
    GoRoute(path: Routes.importCsv, builder: (_, _) => const ImportScreen()),
    GoRoute(path: Routes.backup, builder: (_, _) => const BackupScreen()),
    GoRoute(
      path: Routes.sync,
      builder: (_, _) => const SyncScreen(),
      routes: [
        GoRoute(path: 'conflicts', builder: (_, _) => const ConflictsScreen()),
        GoRoute(path: 'password', builder: (_, _) => const NewPasswordScreen()),
      ],
    ),
  ],
);
