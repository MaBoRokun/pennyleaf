import 'dart:convert';

import '../../domain/currency.dart';
import '../../domain/failure.dart';
import '../database.dart';
import '../default_categories.dart';
import '../records.dart';
import 'repository.dart';

/// Settings that change how the data is read. Null until onboarding is done.
typedef LedgerSettings = ({Currency base, int monthStartDay});

final class SettingsRepository extends Repository {
  SettingsRepository(super.store, {required super.clock, required super.newId});

  static const _base = 'baseCurrency';
  static const _monthStart = 'monthStartDay';

  Stream<LedgerSettings?> watchLedger() => watch([db.settings], ledger);

  Future<LedgerSettings?> ledger() async {
    final rows = await db.select(db.settings).get();
    final values = {for (final r in rows) r.id: r.value};
    final base = Currency.tryOf(values[_base] ?? '');
    final day = int.tryParse(values[_monthStart] ?? '') ?? 1;
    return base == null ? null : (base: base, monthStartDay: day.clamp(1, 28));
  }

  /// Prepares an empty database: settings and default categories. The IDs are
  /// fixed, so two devices that set up separately end up with one set.
  Future<Result<void>> setUp(Currency base, String languageCode) =>
      write(() async {
        await store.put(Setting(_base, base.code), generated: true);
        await store.put(const Setting(_monthStart, '1'), generated: true);
        for (final category in defaultCategories(languageCode)) {
          await store.put(category, generated: true);
        }
      });

  Future<Result<void>> setBase(Currency base) =>
      write(() => store.put(Setting(_base, base.code)));

  Future<Result<void>> setMonthStartDay(int day) =>
      write(() => store.put(Setting(_monthStart, '${day.clamp(1, 28)}')));

  // Drafts

  Future<Json?> draft(String key) async {
    final row = await (db.select(
      db.drafts,
    )..where((d) => d.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.json) as Json;
  }

  Future<void> saveDraft(String key, Json value) => db
      .into(db.drafts)
      .insertOnConflictUpdate(
        DraftsCompanion.insert(key: key, json: jsonEncode(value)),
      );

  Future<void> clearDraft(String key) =>
      (db.delete(db.drafts)..where((d) => d.key.equals(key))).go();
}
