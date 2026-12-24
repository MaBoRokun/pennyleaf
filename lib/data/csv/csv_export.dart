import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import 'csv_codec.dart';

/// Header of the app's own files. Import recognizes it and needs no mapping.
const exportHeader = [
  'Pennyleaf ID',
  'Date',
  'Type',
  'Amount',
  'Currency',
  'Account',
  'To account',
  'Received',
  'Received currency',
  'Category',
  'Payee',
  'Note',
  'Tags',
];

/// One line per transaction, or one per split. Lines of a split transaction
/// share an ID. Amounts are signed and always use a decimal point.
String exportCsv(
  List<Transaction> transactions, {
  required Map<String, Account> accounts,
  required Map<String, Category> categories,
}) {
  String money(int minor, Currency currency) =>
      Money(minor, currency).toDecimalString();

  Iterable<List<String>> rows() sync* {
    yield exportHeader;
    for (final t in transactions) {
      final account = accounts[t.accountId]!;
      final to = accounts[t.toAccountId];
      final splits = t.splits.isEmpty
          ? [(categoryId: '', minor: t.minor)]
          : t.splits;
      for (final split in splits) {
        yield [
          neutralizeCell(t.id),
          '${t.date}',
          t.kind.name,
          money(split.minor, account.currency),
          account.currency.code,
          neutralizeCell(account.name),
          if (to == null) ...[
            '',
            '',
            '',
          ] else ...[
            neutralizeCell(to.name),
            money(t.toMinor!, to.currency),
            to.currency.code,
          ],
          neutralizeCell(categories[split.categoryId]?.name ?? ''),
          neutralizeCell(t.payee),
          neutralizeCell(t.note),
          neutralizeCell(t.tags.join('; ')),
        ];
      }
    }
  }

  // The byte order mark makes Excel read the file as UTF-8.
  return '\uFEFF${encodeCsv(rows())}';
}
