import '../data/repositories/transactions_repository.dart';
import '../domain/calendar_date.dart';
import '../domain/entities.dart';

/// Turns a filter into a path and back, so a chart, an account and a deep link
/// all open the same filtered list.
String filteredTransactionsPath(TransactionFilter f, {String? title}) => Uri(
  path: '/transactions/filtered',
  queryParameters: {
    'title': ?title,
    if (f.text.isNotEmpty) 'text': f.text,
    if (f.kind case final kind?) 'kind': kind.name,
    'account': ?f.accountId,
    if (f.categoryIds.isNotEmpty) 'category': [...f.categoryIds],
    'tag': ?f.tag,
    if (f.range case (:final start, :final end)) ...{
      'from': '$start',
      'to': '$end',
    },
    if (f.minMinor case final min?) 'min': '$min',
    if (f.maxMinor case final max?) 'max': '$max',
  },
).toString();

/// Ignores parts that make no sense instead of failing on a bad link.
TransactionFilter filterFromQuery(Map<String, List<String>> query) {
  String? one(String key) => query[key]?.firstOrNull;
  final from = CalendarDate.tryParse(one('from') ?? '');
  final to = CalendarDate.tryParse(one('to') ?? '');
  return TransactionFilter(
    text: one('text') ?? '',
    kind: TransactionKind.values.asNameMap()[one('kind')],
    accountId: one('account'),
    categoryIds: {...?query['category']},
    tag: one('tag'),
    range: from == null || to == null || to < from
        ? null
        : (start: from, end: to),
    minMinor: int.tryParse(one('min') ?? ''),
    maxMinor: int.tryParse(one('max') ?? ''),
  );
}
