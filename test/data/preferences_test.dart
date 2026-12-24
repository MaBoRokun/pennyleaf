import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Object fields(Preferences p) => (
    (p.theme, p.languageCode, p.hideAmounts, p.lockEnabled),
    (p.lockDelaySeconds, p.recurringReminders, p.budgetReminders),
    (p.session, p.accountUserId, '${p.sentAlerts}'),
  );

  test('starts with safe defaults', () async {
    final store = await SharedPreferencesStore.open();
    expect(fields(store.read()), fields(const Preferences()));
  });

  test('a change is one write, so it is stored completely or not', () async {
    final store = await SharedPreferencesStore.open();
    await store.write(
      const Preferences(session: SessionKind.account, accountUserId: 'u'),
    );
    expect(await SharedPreferencesAsync().getKeys(), hasLength(1));
  });

  test('keeps every preference for the next start', () async {
    const changed = Preferences(
      theme: ThemeChoice.dark,
      languageCode: 'uk',
      hideAmounts: true,
      lockEnabled: true,
      lockDelaySeconds: 300,
      recurringReminders: true,
      budgetReminders: true,
      session: SessionKind.account,
      accountUserId: 'u',
      sentAlerts: ['a|2026-01-01|near'],
    );
    await (await SharedPreferencesStore.open()).write(changed);
    final again = await SharedPreferencesStore.open();
    expect(fields(again.read()), fields(changed));

    // Going back to "system" and to local data removes the values.
    await again.write(
      changed.copyWith(languageCode: () => null, accountUserId: () => null),
    );
    final last = (await SharedPreferencesStore.open()).read();
    expect((last.languageCode, last.accountUserId), (null, null));
  });
}
