import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/background.dart';
import '../data/database_opener.dart';
import '../data/ledger.dart';
import '../data/platform/platform.dart';
import '../data/preferences.dart';
import '../data/repositories/accounts_repository.dart';
import '../data/repositories/planning_repository.dart';
import '../data/repositories/repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/transactions_repository.dart';
import '../data/sample_data.dart';
import '../domain/budget.dart';
import '../domain/calendar_date.dart';
import '../domain/entities.dart' as domain;

// What `main` provides. Each entry point and each test supplies its own.

Never _missing() => throw UnimplementedError('Provided by main()');

final databaseOpenerProvider = Provider<DatabaseOpener>((_) => _missing());
final preferencesStoreProvider = Provider<PreferencesStore>((_) => _missing());
final fileGatewayProvider = Provider<FileGateway>((_) => _missing());
final deviceAuthProvider = Provider<DeviceAuth>((_) => _missing());
final screenPrivacyProvider = Provider<ScreenPrivacy>((_) => _missing());
final remindersProvider = Provider<Reminders>((_) => _missing());
final clockProvider = Provider<Clock>((_) => DateTime.now);
final backgroundProvider = Provider<Background>((_) => runInBackground);
final idGeneratorProvider = Provider<IdGenerator>((_) => const Uuid().v4);

/// The web demo has only sample data, and a browser cannot lock the app or
/// notify reliably. The UI leaves those features out.
final isDemoProvider = Provider<bool>((_) => false);

// Device preferences

final preferencesProvider =
    NotifierProvider<PreferencesController, Preferences>(
      PreferencesController.new,
    );

final class PreferencesController extends Notifier<Preferences> {
  @override
  Preferences build() => ref.watch(preferencesStoreProvider).read();

  /// Shows the change at once. If it cannot be stored it is taken back, so that
  /// no switch promises something that is gone after a restart.
  Future<void> update(Preferences Function(Preferences) change) async {
    final before = state;
    final after = state = change(before);
    try {
      await ref.read(preferencesStoreProvider).write(after);
    } on Exception {
      if (identical(state, after)) state = before;
    }
  }
}

// The open database

@immutable
final class Session {
  const Session(this.kind, this.ledger, {this.userId});
  final SessionKind kind;
  final Ledger ledger;
  final String? userId;
}

final sessionProvider = AsyncNotifierProvider<SessionController, Session>(
  SessionController.new,
);

/// Opens one database at a time: local data, sample data or an account's data.
/// They are separate files, so leaving one never touches another.
final class SessionController extends AsyncNotifier<Session> {
  Future<void>? _closing;

  @override
  Future<Session> build() async {
    // Two connections to one file must never overlap.
    await _closing;
    final preferences = ref.read(preferencesProvider);
    final kind = ref.read(isDemoProvider)
        ? SessionKind.sample
        : preferences.session;
    return _open(kind, preferences.accountUserId);
  }

  static String databaseName(SessionKind kind, String? userId) =>
      switch (kind) {
        SessionKind.local => 'local',
        SessionKind.sample => 'sample',
        SessionKind.account => 'account-$userId',
      };

  Future<Session> _open(SessionKind kind, String? userId) async {
    final db = await ref
        .read(databaseOpenerProvider)
        .open(databaseName(kind, userId));
    final ledger = Ledger(
      db,
      clock: ref.read(clockProvider),
      newId: ref.read(idGeneratorProvider),
      background: ref.read(backgroundProvider),
      syncs: kind == SessionKind.account,
    );
    if (kind == SessionKind.sample) await _fillSample(ledger);
    ref.onDispose(() => _closing = ledger.close());
    return Session(kind, ledger, userId: userId);
  }

  /// Samples end today and are in one language, so they are written again on
  /// another day or after a change of language.
  Future<void> _fillSample(Ledger ledger) async {
    final today = ledger.settings.today;
    final marker = await ledger.settings.draft('sample');
    final language = _language();
    if (marker?['day'] == '$today' && marker?['language'] == language) return;
    await ledger.store.db.transaction(() async {
      await ledger.store.clear();
      await ledger.store.insertAll([
        for (final r in sampleRecords(today, language))
          (value: r, deleted: false),
      ]);
      await ledger.settings.saveDraft('sample', {
        'day': '$today',
        'language': language,
      });
    });
  }

  String _language() =>
      ref.read(preferencesProvider).languageCode ??
      PlatformDispatcher.instance.locale.languageCode;

  Future<void> switchTo(SessionKind kind, {String? userId}) async {
    await ref
        .read(preferencesProvider.notifier)
        .update((p) => p.copyWith(session: kind, accountUserId: () => userId));
    ref.invalidateSelf();
    await future;
  }

  /// Sets unreadable files aside and starts with an empty database.
  Future<void> startFresh() async {
    await ref.read(databaseOpenerProvider).setAside(ref.read(clockProvider)());
    await switchTo(SessionKind.local);
  }

  /// Opens the database again after a problem that may be temporary.
  void retry() => ref.invalidateSelf();
}

/// The open ledger. Only read it below the app gate, which waits for it.
final ledgerProvider = Provider<Ledger>(
  (ref) => ref.watch(sessionProvider).requireValue.ledger,
);

// Shared live data

final ledgerSettingsProvider = StreamProvider<LedgerSettings?>(
  (ref) => ref.watch(ledgerProvider).settings.watchLedger(),
);

/// Changes when the date does, so that "today" is right after midnight.
final todayProvider = NotifierProvider<TodayController, CalendarDate>(
  TodayController.new,
);

final class TodayController extends Notifier<CalendarDate> {
  @override
  CalendarDate build() {
    final now = ref.watch(clockProvider)();
    // Constructing the date handles days of 23 and 25 hours.
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final timer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      ref.invalidateSelf,
    );
    ref.onDispose(timer.cancel);
    return CalendarDate.of(now);
  }
}

/// The current budget month.
final currentPeriodProvider = Provider<DateRange>((ref) {
  final day = ref.watch(ledgerSettingsProvider).value?.monthStartDay ?? 1;
  return budgetPeriod(ref.watch(todayProvider), day);
});

final accountsProvider = StreamProvider<List<AccountBalance>>(
  (ref) => ref.watch(ledgerProvider).accounts.watchAll(),
);

/// Every account by ID, deleted ones included.
final accountNamesProvider = StreamProvider<Map<String, domain.Account>>(
  (ref) => ref.watch(ledgerProvider).accounts.watchNames(),
);

/// Every category by ID in display order, deleted ones included.
final categoriesProvider = StreamProvider<Map<String, domain.Category>>(
  (ref) => ref
      .watch(ledgerProvider)
      .categories
      .watchAll()
      .map((all) => {for (final c in all) c.id: c}),
);

final ratesProvider = StreamProvider<List<domain.ExchangeRate>>(
  (ref) => ref.watch(ledgerProvider).planning.watchRates(),
);

final tagsProvider = StreamProvider.autoDispose<List<String>>(
  (ref) => ref.watch(ledgerProvider).transactions.watchTags(),
);

final budgetsProvider = StreamProvider.autoDispose
    .family<List<BudgetView>, DateRange>(
      (ref, period) => ref.watch(ledgerProvider).planning.watchBudgets(period),
    );

final occurrencesProvider = StreamProvider((ref) {
  // Recalculated on a new day.
  ref.watch(todayProvider);
  return ref.watch(ledgerProvider).planning.watchOccurrences();
});

typedef TransactionQuery = ({TransactionFilter filter, int limit});

final transactionsProvider = StreamProvider.autoDispose
    .family<List<domain.Transaction>, TransactionQuery>(
      (ref, query) => ref
          .watch(ledgerProvider)
          .transactions
          .watchList(query.filter, limit: query.limit),
    );
