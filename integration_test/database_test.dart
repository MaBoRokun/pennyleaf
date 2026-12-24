import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pennyleaf/data/open_database.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the device stores data encrypted with a key it can reopen', (
    _,
  ) async {
    final files = DatabaseFiles(keys: const SecureKeyStore());
    for (final run in [1, 2]) {
      final db = await files.open('encryption_check');
      if (run == 1) {
        await RecordStore(db).put(
          Account(
            id: 'a',
            name: 'Secret wallet',
            type: AccountType.cash,
            currency: Currency.of('UAH'),
          ),
        );
      }
      expect(await db.select(db.accounts).get(), hasLength(1));
      await db.close();
    }
    final File file = await files.file('encryption_check');
    final bytes = String.fromCharCodes(file.readAsBytesSync());
    expect(bytes, isNot(contains('Secret wallet')));
    expect(bytes, isNot(contains('SQLite format 3')));
    await files.delete('encryption_check');
  });
}
