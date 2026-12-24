import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/data/sync/account_service.dart';
import 'package:pennyleaf/data/sync/supabase_account.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

import '../support/device.dart';
import '../support/fake_sync_server.dart';
import '../support/random_user.dart';
import '../support/world.dart';

/// The real client library against the real SQL. It needs a server:
///
/// ```sh
/// supabase start
/// SUPABASE_URL=http://127.0.0.1:54321 SUPABASE_KEY=<publishable key> \
///   flutter test test/sync_server
/// ```
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final url = Platform.environment['SUPABASE_URL'];
  final key = Platform.environment['SUPABASE_KEY'];
  final skip = url == null || key == null
      ? 'No server: set SUPABASE_URL and SUPABASE_KEY'
      : null;
  final run = DateTime.now().microsecondsSinceEpoch;
  var users = 0;

  SupabaseAccount connect() => SupabaseAccount.withClient(
    SupabaseClient(
      url!,
      key!,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
      ),
    ),
  );

  /// Two devices of one new user.
  Future<(SupabaseAccount, Device, Device)> twoDevices() async {
    final email = 'user${run}_${users++}@example.test';
    final first = connect();
    expect(await first.signUp(email, 'a good password'), isNull);
    final second = connect();
    expect(await second.signIn(email, 'a good password'), isNull);
    return (
      first,
      Device('a$users', first.server),
      Device('b$users', second.server),
    );
  }

  group('against a server', skip: skip, () {
    test('two devices exchange every kind of record', () async {
      final (_, a, b) = await twoDevices();
      await a.w.seed();
      ok(
        await a.w.transactions.save(expense('t', -100, tags: ['x'], note: 'ї')),
      );
      ok(
        await a.w.transactions.save(
          transfer('m', 'a', 'u', 4100, received: 100),
        ),
      );
      ok(
        await a.w.planning.saveBudget(
          id: null,
          categoryId: 'food',
          currency: uah,
          rollover: true,
          period: (start: d('2026-03-01'), end: d('2026-03-31')),
          minor: 5000,
        ),
      );
      await a.sync();
      await b.sync();
      expect((await a.w.sync.counts()).refused, 0);
      expect(await b.contents(), await a.contents());
      expect(await b.w.balance('a'), -4200);
    });

    test('conflicts and lost answers behave as in the simulation', () async {
      final (_, a, b) = await twoDevices();
      await a.w.seed();
      ok(await a.w.transactions.save(expense('t', -100)));
      await a.sync();
      await b.sync();
      ok(await a.w.transactions.save(expense('t', -200, payee: 'a')));
      a.server.loseNextAnswer = true;
      await expectLater(a.sync(), throwsA(isA<SyncException>()));
      ok(await b.w.transactions.save(expense('t', -300, payee: 'b')));
      await b.sync();
      await a.sync();
      expect((await a.w.transactions.find('t'))!.payee, 'b');
      final lost = (await b.w.sync.conflicts()).single.value as Transaction;
      expect(lost.payee, 'a');
    });

    test('both devices push at the same moment', () async {
      final (_, a, b) = await twoDevices();
      await a.w.seed();
      await a.sync();
      await b.sync();
      for (var i = 0; i < 30; i++) {
        ok(await a.w.transactions.save(expense('a$i', -1 - i)));
        ok(await b.w.transactions.save(expense('b$i', -1 - i)));
      }
      await Future.wait([a.sync(), b.sync()]);
      await a.sync();
      await b.sync();
      expect(
        await a.w.transactions.list(const TransactionFilter()),
        hasLength(60),
      );
      expect(await a.contents(), await b.contents());
    });

    test('another user sees nothing and cannot use foreign records', () async {
      final (_, a, _) = await twoDevices();
      await a.w.seed();
      await a.sync();
      final (stranger, _, _) = await twoDevices();
      final page = await stranger.server.pull(1, 0, limit: 100);
      expect(page.records, isEmpty);
      final answers = await stranger.server.push(1, [
        {
          'opId': '00000000-0000-4000-8000-000000000001',
          'type': 'transaction',
          'id': 'x',
          'base': 0,
          'create': false,
          'deleted': false,
          'data': recordToJson(expense('x', -1)),
        },
      ]);
      expect(answers.single['reason'], 'missing_reference');
    });

    test('errors arrive as problems that the app explains', () async {
      final nobody = connect();
      Matcher problem(SyncProblem p) =>
          throwsA(isA<SyncException>().having((e) => e.problem, 'problem', p));
      await expectLater(
        nobody.server.pull(1, 0, limit: 1),
        problem(SyncProblem.signedOut),
      );
      expect(
        await nobody.signIn('nobody$run@example.test', 'wrong password'),
        AccountProblem.wrongCredentials,
      );
      final (account, _, _) = await twoDevices();
      await expectLater(
        account.server.pull(0, 0, limit: 1),
        problem(SyncProblem.updateApp),
      );
      await expectLater(
        account.server.pull(99, 0, limit: 1),
        problem(SyncProblem.updateServer),
      );
    });

    test('deleting the account removes the data and the sign-in', () async {
      final (account, a, _) = await twoDevices();
      await a.w.seed();
      await a.sync();
      final email = account.user!.email;
      expect(await account.deleteAccount(), isNull);
      expect(account.user, isNull);
      expect(
        await connect().signIn(email, 'a good password'),
        AccountProblem.wrongCredentials,
      );
    });

    for (var seed = 1; seed <= 3; seed++) {
      test('random changes over a bad connection, seed $seed', () async {
        final random = Random(seed);
        final (_, first, second) = await twoDevices();
        final devices = [first, second];
        final networks = [
          for (final x in devices) UnreliableServer(x.server.inner, random),
        ];
        for (final (i, x) in devices.indexed) {
          x.server.inner = networks[i];
          ok(await x.w.settings.setUp(uah, 'en'));
        }
        ok(await first.w.accounts.save(account('a')));
        ok(await first.w.accounts.save(account('b')));
        for (var step = 0; step < 100; step++) {
          final i = random.nextInt(2);
          if (random.nextInt(3) > 0) {
            await randomChange(devices[i].w, random, step);
            continue;
          }
          try {
            await devices[i].sync();
          } on SyncException catch (e) {
            expect(e.problem, SyncProblem.offline);
          }
        }
        for (final n in networks) {
          n.broken = false;
        }
        for (var round = 0; round < 2; round++) {
          for (final x in devices) {
            await x.sync();
          }
        }
        expect(await first.contents(), await second.contents());
        for (final x in devices) {
          final counts = await x.w.sync.counts();
          expect((counts.waiting, counts.refused), (0, 0));
        }
      });
    }
  });
}
