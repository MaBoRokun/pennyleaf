import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sample_data.dart';
import 'package:pennyleaf/domain/entities.dart';

import '../support/world.dart';

void main() {
  for (final (day, language) in [('2026-12-24', 'en'), ('2028-02-29', 'uk')]) {
    test('sample data for $day in $language is valid and repeatable', () async {
      final records = sampleRecords(d(day), language);
      Object flat(List<Object> all) => [
        for (final r in all) (recordId(r), '${recordToJson(r)}'),
      ];
      expect(flat(records), flat(sampleRecords(d(day), language)));

      final w = World(now: d(day).toLocalDateTime());
      final transactions = records.whereType<Transaction>().toList();
      await w.db.transaction(() async {
        for (final r in records) {
          if (r is! Transaction) await w.store.put(r);
        }
        await w.transactions.saveAll(transactions);
      });
      expect(transactions.length, greaterThan(300));
      expect(
        transactions.map((t) => t.id).toSet(),
        hasLength(transactions.length),
      );
      expect(transactions.every((t) => t.date <= d(day)), isTrue);
      expect(transactions.any((t) => t.splits.length > 1), isTrue);
      expect(ok(await w.planning.createDue()), 0, reason: 'rules are settled');
      await w.close();
    });
  }
}
