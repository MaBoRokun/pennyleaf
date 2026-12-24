import 'package:material_ui/material_ui.dart';

import 'data/open_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await DatabaseFiles(keys: const SecureKeyStore()).open('spike');
  final rows = await db.select(db.accounts).get();
  runApp(MaterialApp(home: Text('rows ${rows.length}')));
}
