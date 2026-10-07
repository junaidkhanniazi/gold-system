import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeTransport implements SyncTransport {
  final List<String> upsertOrder = [];
  final Map<String, List<Map<String, dynamic>>> pushedUpserts = {};
  final Map<String, List<String>> pushedDeletes = {};
  PullResult pullResult;
  int _sid = 1000;

  FakeTransport({this.pullResult = const PullResult()});

  @override
  Future<List<ServerAck>> pushUpserts(
      String table, List<Map<String, dynamic>> rows) async {
    upsertOrder.add(table);
    pushedUpserts[table] = rows;
    return rows.map((r) => ServerAck(r['uuid'] as String, _sid++)).toList();
  }

  @override
  Future<void> pushDeletes(
      String table, List<Map<String, dynamic>> tombstones) async {
    pushedDeletes[table] = tombstones.map((t) => t['rowUuid'] as String).toList();
  }

  @override
  Future<PullResult> pull(String? since) async => pullResult;
}

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  // The engine syncs every table in its order list, `branches` included, so the
  // fixture has to carry the v10 multi-branch schema the engine actually meets.
  Future<Database> openSyncableDb() => factory.openDatabase(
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

  test('push: parents before children, FK uuids attached, acks cache serverId',
      () async {
    final db = await openSyncableDb();
    final repo = SyncRepository(db);
    final transport = FakeTransport();
    final engine = SyncEngine(repo, transport);

    final custId = await db.insert('customers', {
      'uuid': 'cust-1', 'name': 'Ali', 'isSynced': 0,
      'updatedAt': '2026-06-09', 'isDeleted': 0,
    });
    await db.insert('sales', {
      'uuid': 'sale-1', 'invoiceNumber': 'INV-1', 'customerId': custId,
      'finalAmount': 5000, 'isSynced': 0, 'updatedAt': '2026-06-09', 'isDeleted': 0,
    });

    await engine.syncAll();

    // customers pushed before sales
    expect(transport.upsertOrder.indexOf('customers') <
        transport.upsertOrder.indexOf('sales'), isTrue);
    // sale payload carried the parent uuid (FK remap)
    expect(transport.pushedUpserts['sales']!.first['customerUuid'], 'cust-1');
    // local rows marked synced + serverId cached
    final cust = (await db.query('customers', where: 'uuid=?', whereArgs: ['cust-1'])).first;
    final sale = (await db.query('sales', where: 'uuid=?', whereArgs: ['sale-1'])).first;
    expect(cust['isSynced'], 1);
    expect(cust['serverId'], isNotNull);
    expect(sale['isSynced'], 1);
    await db.close();
  });

  test('pull: applies server upserts and deletions', () async {
    final db = await openSyncableDb();
    final repo = SyncRepository(db);
    // pre-existing synced rows
    await db.insert('customers', {
      'uuid': 'cust-del', 'name': 'ToDelete', 'isSynced': 1,
      'updatedAt': '2026-06-01', 'isDeleted': 0,
    });

    final transport = FakeTransport(
      pullResult: PullResult(
        serverTime: '2026-06-09T12:00:00Z',
        tables: {
          'categories': TableChanges(upserts: [
            {'uuid': 'cat-new', 'name': 'Pulled', 'serverId': 9, 'updatedAt': '2026-06-09'}
          ]),
          'customers': TableChanges(deletions: [
            const DeletedRef('cust-del', '2026-06-09T00:00:00Z')
          ]),
        },
      ),
    );
    final engine = SyncEngine(repo, transport);

    final cursor = await engine.syncAll(since: null);

    expect(cursor, '2026-06-09T12:00:00Z');
    final cat = await db.query('categories', where: 'uuid=?', whereArgs: ['cat-new']);
    expect(cat.length, 1);
    expect(cat.first['name'], 'Pulled');
    final del = await db.query('customers', where: 'uuid=?', whereArgs: ['cust-del']);
    expect(del, isEmpty, reason: 'server deletion removed the row');
    await db.close();
  });

  test('deletes are pushed for locally tombstoned rows', () async {
    final db = await openSyncableDb();
    final repo = SyncRepository(db);
    final transport = FakeTransport();
    final engine = SyncEngine(repo, transport);

    final id = await db.insert('categories', {
      'uuid': 'k-del', 'name': 'X', 'serverId': 7, 'isSynced': 1,
      'updatedAt': '2026-06-01', 'isDeleted': 0,
    });
    await repo.tombstoneAndDelete('categories', id);

    await engine.syncAll();

    expect(transport.pushedDeletes['categories'], contains('k-del'));
    expect(await db.query('categories', where: 'uuid=?', whereArgs: ['k-del']), isEmpty,
        reason: 'row hard-deleted');
    expect(await repo.pendingTombstones('categories'), isEmpty,
        reason: 'tombstone cleared after push');
    await db.close();
  });
}
