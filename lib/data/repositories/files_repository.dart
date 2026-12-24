import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../background.dart';
import '../backup/backup_codec.dart';
import '../csv/csv_codec.dart';
import '../csv/csv_export.dart';
import '../csv/csv_import.dart';
import '../records.dart';
import 'repository.dart';
import 'transactions_repository.dart';

/// Lets a long import stop between two steps.
final class CancelToken {
  bool cancelled = false;
}

/// CSV and backup files. Parsing and encryption run in another isolate; on the
/// web, which has none, `compute` runs them in place.
final class FilesRepository extends Repository {
  FilesRepository(
    super.store, {
    required super.clock,
    required super.newId,
    required this.transactions,
    this.background = runInBackground,
    this.backupIterations = BackupCodec.defaultIterations,
  });

  final TransactionsRepository transactions;
  final Background background;

  /// Lower only in tests; the value is stored in each file.
  final int backupIterations;

  String fileName(String extension) => 'pennyleaf-$today.$extension';

  Future<Result<Uint8List>> exportAllCsv() => write(() async {
    final all = await transactions.list(const TransactionFilter());
    final accounts = {
      for (final r in await store.list(RecordType.account))
        recordId(r.value): r.value as Account,
    };
    final categories = {
      for (final r in await store.list(RecordType.category))
        recordId(r.value): r.value as Category,
    };
    return background(_encodeCsv, (all, accounts, categories));
  });

  Future<Result<CsvInspection>> inspect(
    Uint8List bytes, {
    required String languageCode,
    CsvEncoding? encoding,
  }) async {
    try {
      final file = await background(_inspect, (bytes, encoding, languageCode));
      return file.rows.isEmpty ? const Err(FileUnreadable()) : Ok(file);
    } on Object {
      return const Err(FileUnreadable());
    }
  }

  Future<Result<CsvPlan>> plan(
    CsvInspection file,
    CsvMapping mapping, {
    required String targetAccountId,
  }) => write(() async {
    final accounts = [
      for (final r in await store.list(RecordType.account))
        if (!r.deleted) r.value as Account,
    ];
    final categories = [
      for (final r in await store.list(RecordType.category))
        if (!r.deleted) r.value as Category,
    ];
    return background(_plan, (
      file,
      mapping,
      CsvContext(
        accounts: accounts,
        categories: categories,
        existing: await transactions.list(const TransactionFilter()),
        targetAccountId: targetAccountId,
        idPrefix: newId(),
        now: clock().millisecondsSinceEpoch,
      ),
    ));
  });

  /// Writes the whole plan or nothing. [token] cancels between chunks, and the
  /// transaction then rolls back.
  Future<Result<int>> commit(
    CsvPlan plan, {
    required bool includeDuplicates,
    CancelToken? token,
    void Function(double progress)? onProgress,
  }) => write(() async {
    final all = [
      ...plan.transactions,
      if (includeDuplicates)
        for (final (i, t) in plan.duplicates.indexed)
          _withId(t, '${newId()}-$i'),
    ];
    await _insert(
      [
        for (final a in plan.newAccounts) (value: a, deleted: false),
        for (final c in plan.newCategories) (value: c, deleted: false),
        for (final t in all) (value: t, deleted: false),
      ],
      token: token,
      onProgress: onProgress,
    );
    await transactions.checkTotals({
      for (final t in all) ...[t.accountId, ?t.toAccountId],
    });
    return all.length;
  });

  Future<void> _insert(
    List<StoredRecord> records, {
    CancelToken? token,
    void Function(double progress)? onProgress,
  }) async {
    const chunk = 500;
    for (var i = 0; i < records.length; i += chunk) {
      if (token?.cancelled ?? false) throw const Abort(Cancelled());
      await store.insertAll(records.skip(i).take(chunk).toList());
      onProgress?.call((i + chunk).clamp(0, records.length) / records.length);
    }
  }

  // Backup

  Future<Result<Uint8List>> createBackup(String password) => write(() async {
    final records = {
      for (final type in RecordType.values) type: await store.list(type),
    };
    return background(_encodeBackup, (records, password, backupIterations));
  });

  /// Checks the whole file first, then replaces everything in one database
  /// transaction. Any failure leaves the current data as it was.
  Future<Result<void>> restoreBackup(Uint8List file, String password) async {
    final Map<RecordType, List<StoredRecord>> records;
    try {
      records = await background(_decodeBackup, (file, password));
    } on AppFailure catch (failure) {
      return Err(failure);
    } on Object {
      return const Err(BackupUnreadable());
    }
    final result = await write(() async {
      await store.clear();
      for (final type in RecordType.values) {
        await _insert(records[type]!);
      }
    });
    // The file was authentic but its records do not fit together.
    return switch (result) {
      Err(failure: UnexpectedFailure()) => const Err(BackupUnreadable()),
      _ => result,
    };
  }
}

Uint8List _encodeCsv(
  (List<Transaction>, Map<String, Account>, Map<String, Category>) input,
) => utf8.encode(exportCsv(input.$1, accounts: input.$2, categories: input.$3));

CsvInspection _inspect((Uint8List, CsvEncoding?, String) input) {
  final (bytes, encoding, language) = input;
  return inspectCsv(
    decodeText(bytes, encoding ?? detectEncoding(bytes, language)),
  );
}

CsvPlan _plan((CsvInspection, CsvMapping, CsvContext) input) =>
    planImport(input.$1, input.$2, input.$3);

Future<Uint8List> _encodeBackup(
  (Map<RecordType, List<StoredRecord>>, String, int) input,
) => BackupCodec.encode(input.$1, input.$2, iterations: input.$3);

Future<Map<RecordType, List<StoredRecord>>> _decodeBackup(
  (Uint8List, String) input,
) => BackupCodec.decode(input.$1, input.$2);

Transaction _withId(Transaction t, String id) => Transaction(
  id: id,
  kind: t.kind,
  date: t.date,
  accountId: t.accountId,
  minor: t.minor,
  toAccountId: t.toAccountId,
  toMinor: t.toMinor,
  splits: t.splits,
  payee: t.payee,
  note: t.note,
  tags: t.tags,
  createdAt: t.createdAt,
);
