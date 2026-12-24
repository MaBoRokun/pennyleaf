import 'entities.dart';

/// Outcome of a repository call.
sealed class Result<T> {
  const Result();
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final AppFailure failure;
}

/// Everything that can go wrong and that the user should hear about. The UI
/// turns each case into a sentence with a next step; see `failureText`.
sealed class AppFailure {
  const AppFailure();
}

final class InvalidTransaction extends AppFailure {
  const InvalidTransaction(this.problem);
  final TransactionProblem problem;
}

final class InvalidName extends AppFailure {
  const InvalidName();
}

final class CurrencyLocked extends AppFailure {
  const CurrencyLocked(this.transactionCount);
  final int transactionCount;
}

final class DifferentCurrencies extends AppFailure {
  const DifferentCurrencies();
}

final class CategoryInUse extends AppFailure {
  const CategoryInUse(this.transactionCount);
  final int transactionCount;
}

final class InvalidCategoryLevel extends AppFailure {
  const InvalidCategoryLevel();
}

final class BudgetExists extends AppFailure {
  const BudgetExists();
}

final class TotalTooLarge extends AppFailure {
  const TotalTooLarge();
}

final class NotFound extends AppFailure {
  const NotFound();
}

final class StorageFull extends AppFailure {
  const StorageFull();
}

/// The file is not an app backup, or it is damaged or cut short.
final class BackupUnreadable extends AppFailure {
  const BackupUnreadable();
}

/// Authenticated decryption cannot tell a wrong password from a changed file.
final class BackupPasswordWrong extends AppFailure {
  const BackupPasswordWrong();
}

final class BackupTooNew extends AppFailure {
  const BackupTooNew();
}

final class FileUnreadable extends AppFailure {
  const FileUnreadable();
}

final class Cancelled extends AppFailure {
  const Cancelled();
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure();
}
