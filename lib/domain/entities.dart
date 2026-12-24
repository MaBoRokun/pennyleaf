import 'calendar_date.dart';
import 'currency.dart';
import 'money.dart';
import 'recurrence.dart';

enum AccountType { cash, card, savings, credit }

final class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    this.openingMinor = 0,
    this.icon = 'wallet',
    this.color = 0,
    this.sortOrder = 0,
    this.archived = false,
    this.deleted = false,
  });

  final String id;
  final String name;
  final AccountType type;
  final Currency currency;
  final int openingMinor;
  final String icon;

  /// Index into the theme's palette, so colors adapt to light and dark.
  final int color;
  final int sortOrder;
  final bool archived;
  final bool deleted;
}

enum CategoryKind { expense, income }

final class Category {
  const Category({
    required this.id,
    required this.name,
    required this.kind,
    this.parentId,
    this.icon = 'tag',
    this.color = 0,
    this.sortOrder = 0,
    this.deleted = false,
  });

  final String id;
  final String name;
  final CategoryKind kind;
  final String? parentId;
  final String icon;
  final int color;
  final int sortOrder;
  final bool deleted;
}

enum TransactionKind { expense, income, transfer, adjustment }

/// Part of a transaction that belongs to one category.
typedef SplitPart = ({String categoryId, int minor});

/// One financial event.
///
/// [minor] is the signed effect on [accountId]: spending is negative, and a
/// refund is an expense with a positive amount. A transfer is a single record
/// that also holds the receiving account and amount, so its two sides cannot
/// be separated.
final class Transaction {
  const Transaction({
    required this.id,
    required this.kind,
    required this.date,
    required this.accountId,
    required this.minor,
    this.toAccountId,
    this.toMinor,
    this.splits = const [],
    this.payee = '',
    this.note = '',
    this.tags = const [],
    this.ruleId,
    this.createdAt = 0,
  });

  final String id;
  final TransactionKind kind;
  final CalendarDate date;
  final String accountId;
  final int minor;
  final String? toAccountId;
  final int? toMinor;
  final List<SplitPart> splits;
  final String payee;
  final String note;
  final List<String> tags;
  final String? ruleId;

  /// Milliseconds since the epoch. It only orders entries within one day.
  final int createdAt;
}

/// Why a transaction cannot be saved.
enum TransactionProblem {
  zeroAmount,
  amountTooLarge,
  sameAccount,
  missingReceiver,
  wrongTransferSign,
  splitMismatch,
  missingCategory,
  textTooLong,
}

const maxNameLength = 80;
const maxPayeeLength = 120;
const maxNoteLength = 1000;
const maxTagLength = 40;
const maxTags = 20;
const maxSplits = 50;

TransactionProblem? validateTransaction(Transaction t) {
  if (t.minor == 0) return TransactionProblem.zeroAmount;
  final amounts = [t.minor, t.toMinor ?? 0, for (final s in t.splits) s.minor];
  if (amounts.any((a) => a.abs() > maxAmountMinor)) {
    return TransactionProblem.amountTooLarge;
  }
  if (t.payee.length > maxPayeeLength ||
      t.note.length > maxNoteLength ||
      t.tags.length > maxTags ||
      t.tags.any((tag) => tag.isEmpty || tag.length > maxTagLength)) {
    return TransactionProblem.textTooLong;
  }
  switch (t.kind) {
    case TransactionKind.transfer:
      if (t.toAccountId == null || t.toMinor == null) {
        return TransactionProblem.missingReceiver;
      }
      if (t.toAccountId == t.accountId) return TransactionProblem.sameAccount;
      if (t.minor > 0 || t.toMinor! <= 0) {
        return TransactionProblem.wrongTransferSign;
      }
    case TransactionKind.expense || TransactionKind.income:
      if (t.splits.isEmpty || t.splits.length > maxSplits) {
        return TransactionProblem.missingCategory;
      }
      // One sign for all parts, so that scaling them to a new total is safe.
      if (t.splits.any((s) => s.minor.sign != t.minor.sign) ||
          checkedSum(t.splits.map((s) => s.minor)) != t.minor) {
        return TransactionProblem.splitMismatch;
      }
    case TransactionKind.adjustment:
      break;
  }
  return null;
}

/// Rescales splits after the total changed, keeping their proportions.
List<SplitPart> rescaleSplits(
  List<SplitPart> splits,
  int newTotal,
  Currency currency,
) {
  if (splits.isEmpty) return const [];
  final parts = Money(
    newTotal,
    currency,
  ).allocate([for (final s in splits) s.minor.abs()]);
  return [
    for (final (i, s) in splits.indexed)
      // A part too small to keep a unit would be an invalid zero split.
      if (parts[i].minor != 0)
        (categoryId: s.categoryId, minor: parts[i].minor),
  ];
}

/// What a recurring rule creates, and when.
final class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.schedule,
    required this.template,
    required this.automatic,
    required this.activeFrom,
  });

  final String id;
  final Schedule schedule;

  /// The transaction to create. Its ID and date are replaced each time.
  final Transaction template;

  /// Creates entries without asking. Otherwise each one waits for a decision.
  final bool automatic;

  /// Occurrences before this date belong to an earlier version of the rule and
  /// are never created or changed again.
  final CalendarDate activeFrom;

  Iterable<CalendarDate> dueThrough(CalendarDate today) =>
      schedule.between(activeFrom, today);

  Transaction occurrence(CalendarDate date, {required int createdAt}) =>
      Transaction(
        id: occurrenceId(id, date),
        kind: template.kind,
        date: date,
        accountId: template.accountId,
        minor: template.minor,
        toAccountId: template.toAccountId,
        toMinor: template.toMinor,
        splits: template.splits,
        payee: template.payee,
        note: template.note,
        tags: template.tags,
        ruleId: id,
        createdAt: createdAt,
      );
}

/// A dated rate entered by the user: one [from] is worth [rate] of [to].
final class ExchangeRate {
  const ExchangeRate({
    required this.from,
    required this.to,
    required this.date,
    required this.rate,
  });

  final Currency from;
  final Currency to;
  final CalendarDate date;
  final Rate rate;

  /// One rate per pair and day, on every device.
  String get id => '${from.code}_${to.code}_$date';
}
