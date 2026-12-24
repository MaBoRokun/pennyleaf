import '../../data/sync/account_service.dart';
import '../../data/sync/sync_server.dart';
import '../../l10n/l10n.dart';

String accountProblemText(AppLocalizations l10n, AccountProblem problem) =>
    switch (problem) {
      AccountProblem.wrongCredentials => l10n.accountWrongCredentials,
      AccountProblem.emailTaken => l10n.accountEmailTaken,
      AccountProblem.weakPassword => l10n.accountWeakPassword,
      AccountProblem.invalidEmail => l10n.accountInvalidEmail,
      AccountProblem.notConfirmed => l10n.accountNotConfirmed,
      AccountProblem.tooManyRequests => l10n.accountTooMany,
      AccountProblem.offline => l10n.accountOffline,
      AccountProblem.failed => l10n.accountFailed,
    };

String syncProblemText(AppLocalizations l10n, SyncProblem problem) =>
    switch (problem) {
      SyncProblem.offline => l10n.syncOffline,
      SyncProblem.signedOut => l10n.syncSignedOut,
      SyncProblem.updateApp => l10n.syncUpdateApp,
      SyncProblem.updateServer => l10n.syncUpdateServer,
      SyncProblem.failed => l10n.syncFailed,
    };
