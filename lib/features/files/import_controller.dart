import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/csv/csv_codec.dart';
import '../../data/csv/csv_import.dart';
import '../../data/ledger.dart';
import '../../data/repositories/files_repository.dart';
import '../../domain/failure.dart';

@immutable
sealed class ImportState {
  const ImportState();
}

/// No file yet, or the last one could not be used.
final class ImportIdle extends ImportState {
  const ImportIdle({this.failure, this.busy = false});
  final AppFailure? failure;
  final bool busy;
}

/// The file is open. [plan] is null while the mapping is incomplete.
final class ImportReview extends ImportState {
  const ImportReview({
    required this.file,
    required this.mapping,
    required this.accountId,
    required this.encoding,
    this.dateOrderConfirmed = false,
    this.plan,
    this.includeDuplicates = false,
    this.failure,
  });

  final CsvInspection file;
  final CsvMapping mapping;
  final String accountId;

  /// Null means detected automatically.
  final CsvEncoding? encoding;

  /// An ambiguous date order is never guessed: the user has to choose.
  final bool dateOrderConfirmed;
  final CsvPlan? plan;
  final bool includeDuplicates;
  final AppFailure? failure;

  bool get mustChooseDates =>
      !file.isOwnExport && file.dateOrders.length > 1 && !dateOrderConfirmed;

  bool get ready =>
      file.isOwnExport ||
      (mapping.columns.containsKey(CsvField.date) &&
          mapping.columns.containsKey(CsvField.amount) &&
          !mustChooseDates);

  int get importCount =>
      (plan?.transactions.length ?? 0) +
      (includeDuplicates ? plan?.duplicates.length ?? 0 : 0);

  ImportReview copyWith({
    CsvInspection? file,
    CsvMapping? mapping,
    String? accountId,
    CsvEncoding? Function()? encoding,
    bool? dateOrderConfirmed,
    CsvPlan? Function()? plan,
    bool? includeDuplicates,
    AppFailure? Function()? failure,
  }) => ImportReview(
    file: file ?? this.file,
    mapping: mapping ?? this.mapping,
    accountId: accountId ?? this.accountId,
    encoding: encoding == null ? this.encoding : encoding(),
    dateOrderConfirmed: dateOrderConfirmed ?? this.dateOrderConfirmed,
    plan: plan == null ? this.plan : plan(),
    includeDuplicates: includeDuplicates ?? this.includeDuplicates,
    failure: failure == null ? this.failure : failure(),
  );
}

final class ImportWriting extends ImportState {
  const ImportWriting(this.progress);
  final double progress;
}

final class ImportDone extends ImportState {
  const ImportDone(this.count);
  final int count;
}

final importProvider =
    NotifierProvider.autoDispose<ImportController, ImportState>(
      ImportController.new,
    );

final class ImportController extends Notifier<ImportState> {
  Uint8List? _bytes;
  String _language = 'en';
  CancelToken? _token;

  /// Discards results of a plan that a newer change has replaced.
  int _planNumber = 0;

  Ledger get _ledger => ref.read(ledgerProvider);

  @override
  ImportState build() {
    ref.onDispose(cancel);
    return const ImportIdle();
  }

  Future<void> open(Uint8List bytes, {required String languageCode}) async {
    _bytes = bytes;
    _language = languageCode;
    state = const ImportIdle(busy: true);
    await _inspect(null);
  }

  Future<void> _inspect(CsvEncoding? encoding) async {
    final result = await _ledger.files.inspect(
      _bytes!,
      languageCode: _language,
      encoding: encoding,
    );
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = ImportIdle(failure: failure);
      case Ok(value: final file):
        final accounts = await _ledger.accounts.all();
        if (!ref.mounted) return;
        state = ImportReview(
          file: file,
          mapping: file.suggestion,
          accountId: accounts.firstOrNull?.account.id ?? '',
          encoding: encoding,
        );
        await _plan();
    }
  }

  Future<void> setEncoding(CsvEncoding? encoding) => _inspect(encoding);

  Future<void> change(ImportReview Function(ImportReview) update) async {
    final current = state;
    if (current is! ImportReview) return;
    state = update(current).copyWith(plan: () => null, failure: () => null);
    await _plan();
  }

  void setIncludeDuplicates(bool value) {
    if (state case final ImportReview current) {
      state = current.copyWith(includeDuplicates: value);
    }
  }

  Future<void> _plan() async {
    final current = state;
    if (current is! ImportReview || !current.ready) return;
    final number = ++_planNumber;
    final result = await _ledger.files.plan(
      current.file,
      current.mapping,
      targetAccountId: current.accountId,
    );
    if (!ref.mounted || number != _planNumber) return;
    if (state case final ImportReview latest) {
      state = switch (result) {
        Ok(:final value) => latest.copyWith(plan: () => value),
        Err(:final failure) => latest.copyWith(failure: () => failure),
      };
    }
  }

  Future<void> commit() async {
    final review = state;
    if (review is! ImportReview || review.plan == null) return;
    final token = _token = CancelToken();
    state = const ImportWriting(0);
    final result = await _ledger.files.commit(
      review.plan!,
      includeDuplicates: review.includeDuplicates,
      token: token,
      onProgress: (p) {
        if (ref.mounted && !token.cancelled) state = ImportWriting(p);
      },
    );
    if (!ref.mounted) return;
    state = switch (result) {
      Ok(:final value) => ImportDone(value),
      Err(:final failure) => review.copyWith(failure: () => failure),
    };
  }

  /// Stops a running import. The database then keeps none of it.
  void cancel() => _token?.cancelled = true;
}
