import 'package:flutter/foundation.dart';

import '../../data/records.dart';
import '../../domain/amount_input.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/recurrence.dart';

/// What the editor was opened for. Part of the provider key.
@immutable
final class EditorArgs {
  const EditorArgs({
    this.transactionId,
    this.ruleId,
    this.isRule = false,
    this.accountId,
    this.copyOf,
    this.occurrence,
  });

  /// Edits this transaction. Null creates a new one.
  final String? transactionId;

  /// Edits this recurring rule.
  final String? ruleId;

  /// Creates or edits a rule instead of a single transaction.
  final bool isRule;
  final String? accountId;
  final String? copyOf;

  /// Edits one occurrence of a rule that has not been created yet.
  final String? occurrence;

  bool get isPlainNew =>
      transactionId == null && !isRule && copyOf == null && occurrence == null;

  @override
  bool operator ==(Object other) =>
      other is EditorArgs &&
      other.transactionId == transactionId &&
      other.ruleId == ruleId &&
      other.isRule == isRule &&
      other.accountId == accountId &&
      other.copyOf == copyOf &&
      other.occurrence == occurrence;

  @override
  int get hashCode =>
      Object.hash(transactionId, ruleId, isRule, accountId, copyOf, occurrence);
}

/// How a rule repeats, as the form shows it.
@immutable
final class RepeatInput {
  const RepeatInput({
    this.frequency = Frequency.monthly,
    this.interval = 1,
    this.until,
    this.count,
    this.automatic = true,
  });

  final Frequency frequency;
  final int interval;
  final CalendarDate? until;
  final int? count;
  final bool automatic;

  RepeatInput copyWith({
    Frequency? frequency,
    int? interval,
    CalendarDate? Function()? until,
    int? Function()? count,
    bool? automatic,
  }) => RepeatInput(
    frequency: frequency ?? this.frequency,
    interval: interval ?? this.interval,
    until: until == null ? this.until : until(),
    count: count == null ? this.count : count(),
    automatic: automatic ?? this.automatic,
  );

  Schedule schedule(CalendarDate start) => Schedule(
    frequency: frequency,
    start: start,
    interval: interval,
    until: until,
    count: count,
  );
}

enum AmountField { amount, received }

@immutable
final class EditorState {
  const EditorState({
    required this.id,
    required this.isNew,
    required this.kind,
    required this.date,
    this.amountText = '',
    this.receivedText = '',
    this.field = AmountField.amount,
    this.accountId,
    this.toAccountId,
    this.categoryId,
    this.splits = const [],
    this.refund = false,
    this.payee = '',
    this.note = '',
    this.tags = const [],
    this.repeat,
    this.ruleId,
    this.createdAt,
    this.saving = false,
    this.changed = false,
    this.restored = false,
  });

  final String id;
  final bool isNew;
  final TransactionKind kind;
  final CalendarDate date;

  /// What was typed on the keypad, possibly a calculation such as `12+3`.
  final String amountText;

  /// Amount that arrives in another currency.
  final String receivedText;
  final AmountField field;
  final String? accountId;
  final String? toAccountId;
  final String? categoryId;

  /// Parts of the amount as they were last edited. When the total changes
  /// afterwards they are scaled to fit; see [EditorState.scaledSplits].
  final List<SplitPart> splits;
  final bool refund;
  final String payee;
  final String note;
  final List<String> tags;
  final RepeatInput? repeat;

  /// The rule that created this transaction.
  final String? ruleId;
  final int? createdAt;
  final bool saving;

  /// Whether the user changed anything, so leaving needs a question.
  final bool changed;

  /// Whether this input came back from an interrupted session.
  final bool restored;

  EditorState copyWith({
    TransactionKind? kind,
    CalendarDate? date,
    String? amountText,
    String? receivedText,
    AmountField? field,
    String? accountId,
    String? Function()? toAccountId,
    String? Function()? categoryId,
    List<SplitPart>? splits,
    bool? refund,
    String? payee,
    String? note,
    List<String>? tags,
    RepeatInput? Function()? repeat,
    bool? saving,
    bool? changed,
    bool? restored,
  }) => EditorState(
    id: id,
    isNew: isNew,
    kind: kind ?? this.kind,
    date: date ?? this.date,
    amountText: amountText ?? this.amountText,
    receivedText: receivedText ?? this.receivedText,
    field: field ?? this.field,
    accountId: accountId ?? this.accountId,
    toAccountId: toAccountId == null ? this.toAccountId : toAccountId(),
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    splits: splits ?? this.splits,
    refund: refund ?? this.refund,
    payee: payee ?? this.payee,
    note: note ?? this.note,
    tags: tags ?? this.tags,
    repeat: repeat == null ? this.repeat : repeat(),
    ruleId: ruleId,
    createdAt: createdAt,
    saving: saving ?? this.saving,
    changed: changed ?? this.changed,
    restored: restored ?? this.restored,
  );

  bool get isTransfer => kind == TransactionKind.transfer;
  bool get hasCategory => !isTransfer && kind != TransactionKind.adjustment;

  /// Absolute amount, or null while the text is not a complete amount.
  int? minor(Currency currency) => _parse(amountText, currency);

  int? received(Currency currency) => _parse(receivedText, currency);

  static int? _parse(String text, Currency currency) =>
      switch (parseAmount(text, currency)) {
        AmountValue(:final minor) => minor,
        AmountInvalid() => null,
      };

  /// The sign that this kind of entry has on its account.
  int get sign => switch (kind) {
    TransactionKind.income => refund ? -1 : 1,
    TransactionKind.expense => refund ? 1 : -1,
    TransactionKind.transfer => -1,
    TransactionKind.adjustment => refund ? -1 : 1,
  };

  /// [splits] adjusted to a total of [minor], signed.
  List<SplitPart> scaledSplits(int minor, Currency currency) =>
      rescaleSplits(splits, sign * minor, currency);

  Transaction? toTransaction(
    Currency currency,
    Currency? toCurrency, {
    required int now,
  }) {
    final amount = minor(currency);
    final account = accountId;
    if (amount == null || account == null) return null;
    final signed = sign * amount;
    return Transaction(
      id: id,
      kind: kind,
      date: date,
      accountId: account,
      minor: signed,
      toAccountId: isTransfer ? toAccountId : null,
      toMinor: !isTransfer || toCurrency == null
          ? null
          : toCurrency == currency
          ? amount
          : received(toCurrency),
      splits: !hasCategory
          ? const []
          : splits.isNotEmpty
          ? scaledSplits(amount, currency)
          : [if (categoryId case final id?) (categoryId: id, minor: signed)],
      payee: payee.trim(),
      note: note.trim(),
      tags: tags,
      ruleId: ruleId,
      createdAt: createdAt ?? now,
    );
  }

  Json toDraft() => {
    'id': id,
    'isNew': isNew,
    'kind': kind.name,
    'date': '$date',
    'amount': amountText,
    'received': receivedText,
    'accountId': accountId,
    'toAccountId': toAccountId,
    'categoryId': categoryId,
    'splits': [
      for (final s in splits) {'categoryId': s.categoryId, 'minor': s.minor},
    ],
    'refund': refund,
    'payee': payee,
    'note': note,
    'tags': tags,
    'ruleId': ruleId,
    'createdAt': createdAt,
    if (repeat case final r?)
      'repeat': {
        'frequency': r.frequency.name,
        'interval': r.interval,
        'until': r.until?.toString(),
        'count': r.count,
        'automatic': r.automatic,
      },
  };

  static EditorState fromDraft(Json json) => EditorState(
    id: json['id']! as String,
    isNew: json['isNew']! as bool,
    kind: TransactionKind.values.byName(json['kind']! as String),
    date: CalendarDate.parse(json['date']! as String),
    amountText: json['amount']! as String,
    receivedText: json['received']! as String,
    accountId: json['accountId'] as String?,
    toAccountId: json['toAccountId'] as String?,
    categoryId: json['categoryId'] as String?,
    splits: [
      for (final s in (json['splits']! as List<Object?>).cast<Json>())
        (categoryId: s['categoryId']! as String, minor: s['minor']! as int),
    ],
    refund: json['refund']! as bool,
    payee: json['payee']! as String,
    note: json['note']! as String,
    tags: (json['tags']! as List<Object?>).cast<String>(),
    ruleId: json['ruleId'] as String?,
    createdAt: json['createdAt'] as int?,
    repeat: switch (json['repeat']) {
      final Json r => RepeatInput(
        frequency: Frequency.values.byName(r['frequency']! as String),
        interval: r['interval']! as int,
        until: switch (r['until']) {
          final String text => CalendarDate.parse(text),
          _ => null,
        },
        count: r['count'] as int?,
        automatic: r['automatic']! as bool,
      ),
      _ => null,
    },
    changed: true,
    restored: true,
  );
}
