import '../domain/entities.dart';
import '../domain/failure.dart';
import '../l10n/l10n.dart';

/// One sentence about what happened and what to do next.
String failureText(AppLocalizations l10n, AppFailure failure) =>
    switch (failure) {
      InvalidTransaction(:final problem) => switch (problem) {
        TransactionProblem.zeroAmount => l10n.problemZeroAmount,
        TransactionProblem.amountTooLarge => l10n.problemAmountTooLarge,
        TransactionProblem.sameAccount => l10n.problemSameAccount,
        TransactionProblem.missingReceiver => l10n.problemMissingReceiver,
        TransactionProblem.wrongTransferSign => l10n.problemTransferAmounts,
        TransactionProblem.splitMismatch => l10n.problemSplitMismatch,
        TransactionProblem.missingCategory => l10n.problemMissingCategory,
        TransactionProblem.textTooLong => l10n.problemTextTooLong,
      },
      InvalidName() => l10n.failureInvalidName,
      CurrencyLocked(:final transactionCount) => l10n.failureCurrencyLocked(
        transactionCount,
      ),
      DifferentCurrencies() => l10n.failureDifferentCurrencies,
      CategoryInUse(:final transactionCount) => l10n.failureCategoryInUse(
        transactionCount,
      ),
      InvalidCategoryLevel() => l10n.failureCategoryLevel,
      BudgetExists() => l10n.failureBudgetExists,
      TotalTooLarge() => l10n.failureTotalTooLarge,
      NotFound() => l10n.failureNotFound,
      StorageFull() => l10n.failureStorageFull,
      BackupUnreadable() => l10n.failureBackupUnreadable,
      BackupPasswordWrong() => l10n.failureBackupPassword,
      BackupTooNew() => l10n.failureBackupTooNew,
      FileUnreadable() => l10n.failureFileUnreadable,
      Cancelled() => l10n.failureCancelled,
      UnexpectedFailure() => l10n.failureUnexpected,
    };
