import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/ledger.dart';
import '../../data/records.dart';
import '../../domain/amount_input.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import 'editor_state.dart';

/// The unsaved form, if there is one. The overview offers to continue it.
final draftProvider = FutureProvider.autoDispose<EditorState?>((ref) async {
  final json = await ref.watch(ledgerProvider).settings.draft(draftKey);
  return json == null ? null : EditorState.fromDraft(json);
});

const draftKey = 'transaction';

final editorProvider = AsyncNotifierProvider.autoDispose
    .family<EditorController, EditorState, EditorArgs>(EditorController.new);

/// Form state of the transaction editor and the recurring rule editor.
final class EditorController extends AsyncNotifier<EditorState> {
  EditorController(this.args);

  final EditorArgs args;
  Future<void> _draftWrites = Future.value();

  Ledger get _ledger => ref.read(ledgerProvider);

  @override
  Future<EditorState> build() async {
    ref.watch(ledgerProvider);
    final today = ref.read(todayProvider);
    final id = ref.read(idGeneratorProvider)();
    if (args.isRule) return _forRule(id, today);
    if (args.transactionId case final existing?) {
      final draft = await _draft();
      if (draft != null && !draft.isNew && draft.id == existing) return draft;
      final t = await _ledger.transactions.find(existing);
      if (t == null) throw const NotFound();
      return _fromTransaction(t, await _currencies(), isNew: false);
    }
    if (args.copyOf case final source?) {
      final t = await _ledger.transactions.find(source);
      if (t == null) throw const NotFound();
      final copy = _fromTransaction(t, await _currencies(), isNew: true);
      return EditorState.fromDraft(
        copy.toDraft()
          ..['id'] = id
          ..['date'] = '$today'
          ..['ruleId'] = null
          ..['createdAt'] = null,
      ).copyWith(changed: false, restored: false);
    }
    if (args.occurrence case final occurrence?) {
      return _forOccurrence(occurrence);
    }
    final draft = await _draft();
    if (draft != null && draft.isNew) return draft;
    return EditorState(
      id: id,
      isNew: true,
      kind: TransactionKind.expense,
      date: today,
      accountId: args.accountId ?? await _usualAccount(),
    );
  }

  Future<EditorState?> _draft() async {
    final json = await _ledger.settings.draft(draftKey);
    return json == null ? null : EditorState.fromDraft(json);
  }

  Future<EditorState> _forRule(String id, CalendarDate today) async {
    if (args.ruleId == null) {
      return EditorState(
        id: id,
        isNew: true,
        kind: TransactionKind.expense,
        date: today,
        accountId: args.accountId ?? await _usualAccount(),
        repeat: const RepeatInput(),
      );
    }
    final rules = await _ledger.planning.rules();
    final rule = rules.where((r) => r.id == args.ruleId).firstOrNull;
    if (rule == null) throw const NotFound();
    final sample = rule.occurrence(rule.schedule.start, createdAt: 0);
    final form = _fromTransaction(sample, await _currencies(), isNew: false);
    return EditorState.fromDraft(form.toDraft()..['id'] = rule.id).copyWith(
      changed: false,
      restored: false,
      repeat: () => RepeatInput(
        frequency: rule.schedule.frequency,
        interval: rule.schedule.interval,
        until: rule.schedule.until,
        count: rule.schedule.count,
        automatic: rule.automatic,
      ),
    );
  }

  Future<EditorState> _forOccurrence(String occurrence) async {
    final cut = occurrence.lastIndexOf('_');
    final date = CalendarDate.tryParse(occurrence.substring(cut + 1));
    final rules = await _ledger.planning.rules();
    final rule = rules
        .where((r) => cut > 0 && r.id == occurrence.substring(0, cut))
        .firstOrNull;
    if (rule == null || date == null) throw const NotFound();
    return _fromTransaction(
      rule.occurrence(
        date,
        createdAt: ref.read(clockProvider)().millisecondsSinceEpoch,
      ),
      await _currencies(),
      isNew: false,
    );
  }

  /// The account of the latest entry, or the first active one.
  Future<String?> _usualAccount() async {
    final active = [
      for (final a in await _ledger.accounts.all())
        if (!a.account.archived) a.account.id,
    ];
    final latest = await _ledger.transactions.latestAccount();
    return active.contains(latest) ? latest : active.firstOrNull;
  }

  Future<Map<String, Currency>> _currencies() async => {
    for (final a in await _ledger.store.list(RecordType.account))
      recordId(a.value): (a.value as Account).currency,
  };

  static EditorState _fromTransaction(
    Transaction t,
    Map<String, Currency> currencies, {
    required bool isNew,
  }) {
    String text(int minor, String account) =>
        Money(minor.abs(), currencies[account]!).toDecimalString();
    final sample = EditorState(id: '', isNew: true, kind: t.kind, date: t.date);
    return EditorState(
      id: t.id,
      isNew: isNew,
      kind: t.kind,
      date: t.date,
      amountText: text(t.minor, t.accountId),
      receivedText: t.toMinor == null ? '' : text(t.toMinor!, t.toAccountId!),
      accountId: t.accountId,
      toAccountId: t.toAccountId,
      categoryId: t.splits.length == 1 ? t.splits.single.categoryId : null,
      splits: t.splits.length > 1 ? t.splits : const [],
      refund: t.minor.sign != sample.sign,
      payee: t.payee,
      note: t.note,
      tags: t.tags,
      ruleId: t.ruleId,
      createdAt: t.createdAt,
    );
  }

  // Changes

  void change(EditorState Function(EditorState) update) {
    final current = state.value;
    if (current == null || current.saving) return;
    final next = update(current);
    // Pressing a key that does nothing is not an unsaved change.
    if (jsonEncode(next.toDraft()) == jsonEncode(current.toDraft())) {
      state = AsyncData(next);
      return;
    }
    state = AsyncData(next.copyWith(changed: true));
    if (!args.isRule) _keepDraft(next);
  }

  /// Writes drafts one after another, so an older one never lands last.
  void _keepDraft(EditorState value) {
    final settings = _ledger.settings;
    _draftWrites = _draftWrites
        .then((_) => settings.saveDraft(draftKey, value.toDraft()))
        // A draft is a convenience. Losing one must not disturb typing.
        .catchError((Object _) {});
  }

  void pressKey(String key, Currency currency) => change(
    (s) => s.field == AmountField.amount
        ? s.copyWith(amountText: pressAmountKey(s.amountText, key, currency))
        : s.copyWith(
            receivedText: pressAmountKey(s.receivedText, key, currency),
          ),
  );

  void clearAmount() => change(
    (s) => s.field == AmountField.amount
        ? s.copyWith(amountText: '')
        : s.copyWith(receivedText: ''),
  );

  /// Puts pasted text such as `1 234,50 ₴` into the active field. Returns
  /// false when it is not an amount.
  bool paste(String text, Currency currency, String groupSeparator) {
    final result = parseAmount(text, currency, groupSeparator: groupSeparator);
    if (result is! AmountValue) return false;
    final plain = Money(result.minor.abs(), currency).toDecimalString();
    change(
      (s) => s.field == AmountField.amount
          ? s.copyWith(amountText: plain)
          : s.copyWith(receivedText: plain),
    );
    return true;
  }

  void setKind(TransactionKind kind) => change(
    (s) => s.kind == kind
        ? s
        : s.copyWith(
            kind: kind,
            // Categories belong to one kind.
            categoryId: () => null,
            splits: const [],
            refund: false,
            field: AmountField.amount,
          ),
  );

  void swapAccounts() => change(
    (s) => s.toAccountId == null
        ? s
        : s.copyWith(accountId: s.toAccountId, toAccountId: () => s.accountId),
  );

  /// Saves once, however often the button is pressed. Returns the failure to
  /// show, or null after success.
  Future<AppFailure?> save() async {
    final current = state.value;
    if (current == null || current.saving) return const Cancelled();
    state = AsyncData(current.copyWith(saving: true));
    final failure = await _save(current);
    if (failure == null) {
      await discardDraft();
    } else if (ref.mounted) {
      state = AsyncData(current);
    }
    return failure;
  }

  Future<AppFailure?> _save(EditorState form) async {
    final currencies = await _currencies();
    final currency = currencies[form.accountId];
    if (currency == null) return const NotFound();
    final now = ref.read(clockProvider)().millisecondsSinceEpoch;
    final t = form.toTransaction(
      currency,
      currencies[form.toAccountId],
      now: now,
    );
    if (t == null || t.minor == 0) {
      return const InvalidTransaction(TransactionProblem.zeroAmount);
    }
    if (form.repeat case final repeat?) return _saveRule(form, t, repeat);
    return switch (await _ledger.transactions.save(t)) {
      Ok() => null,
      Err(:final failure) => failure,
    };
  }

  Future<AppFailure?> _saveRule(
    EditorState form,
    Transaction t,
    RepeatInput repeat,
  ) async {
    final result = await _ledger.planning.saveRule(
      RecurringRule(
        id: form.id,
        schedule: repeat.schedule(form.date),
        template: t,
        automatic: repeat.automatic,
        activeFrom: form.date,
      ),
    );
    switch (result) {
      case Err(:final failure):
        return failure;
      case Ok(value: final rule):
        final today = ref.read(todayProvider);
        // The user has just entered the first one, so do not ask about it.
        if (!args.isRule && !rule.automatic && form.date <= today) {
          await _ledger.planning.confirm((rule: rule, date: form.date));
        }
        await _ledger.planning.createDue();
        return null;
    }
  }

  /// Forgets the unsaved input.
  Future<void> discardDraft() async {
    if (args.isRule) return;
    final settings = _ledger.settings;
    await _draftWrites;
    await settings.clearDraft(draftKey);
    if (ref.mounted) ref.invalidate(draftProvider);
  }
}
