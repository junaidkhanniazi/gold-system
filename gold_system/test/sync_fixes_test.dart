import 'dart:convert';

import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/sync/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Records the order of push/pull calls and can be told to fail.
class _ScriptedTransport implements SyncTransport {
  final List<String> calls = [];
  final Set<String> failPushFor;
  final bool failPull;
  _ScriptedTransport({this.failPushFor = const {}, this.failPull = false});

  @override
  Future<List<ServerAck>> pushUpserts(
      String table, List<Map<String, dynamic>> rows) async {
    calls.add('push:$table');
    if (failPushFor.contains(table)) throw Exception('boom $table');
    return rows.map((r) => ServerAck(r['uuid'] as String, 1)).toList();
  }

  @override
  Future<void> pushDeletes(
      String table, List<Map<String, dynamic>> tombstones) async {}

  PullResult pullResult = const PullResult(serverTime: 'T1');

  @override
  Future<PullResult> pull(String? since) async {
    calls.add('pull');
    if (failPull) throw Exception('server down');
    return pullResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  // The ffi in-memory db is shared until closed, so close it even when a test
  // fails part-way (closing twice is a no-op).
  Future<Database> openDb() async {
    final db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 10,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
          await DatabaseService.applyBranchColumns(db);
        },
      ),
    );
    addTearDown(db.close);
    return db;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('pull matches rows mirrored by the legacy per-domain path', () {
    test('a row with the server id but another uuid is updated, not duplicated',
        () async {
      final db = await openDb();
      final repo = SyncRepository(db);
      // Created on desktop while online: server id cached, uuid stamped locally.
      await db.insert('categories', {
        'uuid': 'local-stamped', 'name': 'Rings', 'serverId': 42,
        'isSynced': 1, 'updatedAt': '2026-06-01', 'isDeleted': 0,
      });

      await repo.applyServerRow('categories', {
        'id': 42, 'uuid': 'server-uuid', 'name': 'Rings v2',
        'updatedAt': '2026-06-09',
      });

      final rows = await db.query('categories');
      expect(rows.length, 1, reason: 'no duplicate');
      expect(rows.first['uuid'], 'server-uuid', reason: 'adopts server uuid');
      expect(rows.first['name'], 'Rings v2');
      await db.close();
    });

    test('a pending local edit keeps its data but still adopts the server uuid',
        () async {
      final db = await openDb();
      final repo = SyncRepository(db);
      await db.insert('categories', {
        'uuid': 'local-stamped', 'name': 'Edited offline', 'serverId': 42,
        'isSynced': 0, 'updatedAt': '2026-06-10', 'isDeleted': 0,
      });

      await repo.applyServerRow('categories', {
        'id': 42, 'uuid': 'server-uuid', 'name': 'Old', 'updatedAt': '2026-06-01',
      });

      final row = (await db.query('categories')).single;
      expect(row['uuid'], 'server-uuid');
      expect(row['name'], 'Edited offline');
      expect(row['isSynced'], 0);
      await db.close();
    });
  });

  group('engine', () {
    test('pulls before it pushes', () async {
      final db = await openDb();
      await db.insert('categories', {
        'uuid': 'c1', 'name': 'A', 'isSynced': 0, 'isDeleted': 0,
      });
      final t = _ScriptedTransport();
      await SyncEngine(SyncRepository(db), t).syncAll();
      expect(t.calls.first, 'pull');
      expect(t.calls, contains('push:categories'));
      await db.close();
    });

    test('one failing table is reported and does not stop the others',
        () async {
      final db = await openDb();
      await db.insert('categories', {
        'uuid': 'c1', 'name': 'A', 'isSynced': 0, 'isDeleted': 0,
      });
      await db.insert('karigars', {
        'uuid': 'k1', 'name': 'B', 'isSynced': 0, 'isDeleted': 0,
      });
      final t = _ScriptedTransport(failPushFor: {'categories'});
      final engine = SyncEngine(SyncRepository(db), t);

      final cursor = await engine.syncAll();

      expect(t.calls, contains('push:karigars'));
      expect(cursor, 'T1');
      expect(engine.errors.single.table, 'categories');
      await db.close();
    });

    test('a failed pull is reported, keeps the cursor, and skips the push',
        () async {
      final db = await openDb();
      await db.insert('categories', {
        'uuid': 'c1', 'name': 'A', 'isSynced': 0, 'isDeleted': 0,
      });
      final t = _ScriptedTransport(failPull: true);
      final engine = SyncEngine(SyncRepository(db), t);

      final cursor = await engine.syncAll(since: 'T0');

      expect(cursor, isNull);
      expect(t.calls, ['pull']);
      expect('${engine.errors.single}', contains('server down'));
      await db.close();
    });

    test('a table whose pull could not be applied keeps the cursor and is not pushed',
        () async {
      final db = await openDb();
      await db.insert('categories', {
        'uuid': 'c1', 'name': 'A', 'isSynced': 0, 'isDeleted': 0,
      });
      final t = _ScriptedTransport()
        ..pullResult = const PullResult(serverTime: 'T1', tables: {
          // SQLite cannot store a map → the insert throws.
          'categories': TableChanges(upserts: [
            {'uuid': 'bad', 'name': {'not': 'storable'}, 'updatedAt': '2026-06-09'}
          ]),
        });
      final engine = SyncEngine(SyncRepository(db), t);

      final cursor = await engine.syncAll(since: 'T0');

      expect(cursor, isNull, reason: 'retry the same window next time');
      expect(t.calls, isNot(contains('push:categories')));
      expect(engine.errors.single.table, 'categories');
      await db.close();
    });

    test('a row deleted here is not brought back by the pull before its delete goes up',
        () async {
      final db = await openDb();
      final repo = SyncRepository(db);
      final id = await db.insert('categories', {
        'uuid': 'local-stamped', 'name': 'Gone', 'serverId': 42,
        'isSynced': 1, 'isDeleted': 0,
      });
      await repo.tombstoneAndDelete('categories', id);
      final t = _ScriptedTransport()
        ..pullResult = const PullResult(serverTime: 'T1', tables: {
          'categories': TableChanges(upserts: [
            {'id': 42, 'uuid': 'server-uuid', 'name': 'Gone',
              'updatedAt': '2026-06-09'}
          ]),
        });

      await SyncEngine(repo, t).syncAll();

      expect(await db.query('categories'), isEmpty);
      await db.close();
    });
  });

  group('REST transport', () {
    Future<T> withServer<T>(
            http.Response Function(http.Request) handler,
            Future<T> Function() body) =>
        http.runWithClient(body, () => MockClient((r) async => handler(r)));

    test('a rejected row is not acked and its reason is recorded', () async {
      final db = await openDb();
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');

      final acks = await withServer(
        (_) => http.Response(
            jsonEncode({'success': false, 'message': 'Invalid category'}), 400),
        () => t.pushUpserts('jewellery_items', [
          {'uuid': 'i1', 'name': 'Ring'}
        ]),
      );

      expect(acks, isEmpty);
      final issue = t.issues.single;
      expect(issue.label, 'Ring');
      expect(issue.code, 400);
      expect(issue.message, 'Invalid category');
      expect(issue.problem, SyncProblem.rejected);
      await db.close();
    });

    test('a parent reference is sent as the parent server id', () async {
      final db = await openDb();
      final catId = await db.insert('categories', {
        'uuid': 'c1', 'name': 'Rings', 'serverId': 77, 'isSynced': 1,
      });
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');
      Map<String, dynamic>? sent;

      final acks = await withServer((r) {
        sent = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'item': {'id': 5}}), 201);
      }, () => t.pushUpserts('jewellery_items', [
            {'uuid': 'i1', 'name': 'Ring', 'categoryId': catId}
          ]));

      expect(sent!['categoryId'], 77);
      expect(acks.single.serverId, 5);
      await db.close();
    });

    test('a row whose parent is not on the server yet waits', () async {
      final db = await openDb();
      final catId = await db.insert('categories', {
        'uuid': 'c1', 'name': 'Rings', 'isSynced': 0,
      });
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');
      var called = false;

      final acks = await withServer((_) {
        called = true;
        return http.Response('{}', 201);
      }, () => t.pushUpserts('jewellery_items', [
            {'uuid': 'i1', 'name': 'Ring', 'categoryId': catId}
          ]));

      expect(called, isFalse);
      expect(acks, isEmpty);
      expect(t.issues.single.label, 'Ring');
      expect(t.issues.single.problem, SyncProblem.waitingForParent);
      await db.close();
    });

    test('a row whose parent was deleted here is sent, not held for ever',
        () async {
      final db = await openDb();
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');
      Map<String, dynamic>? sent;

      await withServer((r) {
        sent = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'item': {'id': 5}}), 201);
      }, () => t.pushUpserts('jewellery_items', [
            {'uuid': 'i1', 'name': 'Ring', 'categoryId': 999}
          ]));

      expect(sent, isNotNull);
      expect(sent!['categoryId'], isNull);
      expect(t.issues, isEmpty);
    });

    test('a refused pull throws instead of looking like "no changes"', () async {
      final db = await openDb();
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');

      await expectLater(
        withServer(
            (_) => http.Response('{"message":"Subscription expired"}', 402),
            () => t.pull(null)),
        throwsA(predicate((e) => '$e'.contains('Subscription expired'))),
      );
      await db.close();
    });

    test('a failed delete throws so its tombstone is kept', () async {
      final db = await openDb();
      final t = RemoteSyncTransport(SyncRepository(db), () async => 'tok',
          baseUrl: 'http://x');

      await expectLater(
        withServer((_) => http.Response('{"message":"nope"}', 500),
            () => t.pushDeletes('categories', [
                  {'rowUuid': 'c1', 'serverId': 9}
                ])),
        throwsA(anything),
      );
      await db.close();
    });
  });
}
