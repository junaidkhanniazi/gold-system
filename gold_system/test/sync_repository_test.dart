import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Exercises the generic SyncRepository against a real (ffi) SQLite engine so
/// the actual DB-level sync behaviour — conflict resolution, tombstones, and
/// FK remapping — is verified, not just the pure logic.
void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  Future<Database> openV5() {
    return factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );
  }

  test('pull does not clobber a pending local edit that is newer', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    // Local pending edit (isSynced=0) with a recent timestamp.
    await db.insert('categories', {
      'uuid': 'c1', 'name': 'Local Name', 'isSynced': 0,
      'updatedAt': '2026-06-09T10:00:00Z', 'isDeleted': 0,
    });
    // Server has an OLDER version.
    await repo.applyServerRow('categories', {
      'uuid': 'c1', 'name': 'Server Name', 'serverId': 99,
      'updatedAt': '2026-06-01T00:00:00Z',
    });
    final row = (await db.query('categories', where: 'uuid=?', whereArgs: ['c1'])).first;
    expect(row['name'], 'Local Name', reason: 'local pending edit preserved');
    expect(row['isSynced'], 0);
    await db.close();
  });

  test('pull applies server row over a clean local row', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    await db.insert('categories', {
      'uuid': 'c2', 'name': 'Old', 'isSynced': 1,
      'updatedAt': '2026-06-01T00:00:00Z', 'isDeleted': 0,
    });
    await repo.applyServerRow('categories', {
      'uuid': 'c2', 'name': 'New', 'serverId': 5, 'updatedAt': '2026-06-09T00:00:00Z',
    });
    final row = (await db.query('categories', where: 'uuid=?', whereArgs: ['c2'])).first;
    expect(row['name'], 'New');
    expect(row['serverId'], 5);
    expect(row['isSynced'], 1);
    await db.close();
  });

  test('pull inserts a brand-new server row', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    await repo.applyServerRow('categories', {
      'uuid': 'c3', 'name': 'Fresh', 'serverId': 7, 'updatedAt': '2026-06-09T00:00:00Z',
    });
    final rows = await db.query('categories', where: 'uuid=?', whereArgs: ['c3']);
    expect(rows.length, 1);
    expect(rows.first['name'], 'Fresh');
    expect(rows.first['isSynced'], 1);
    await db.close();
  });

  test('inbound FK remap: sale customerUuid resolves to local customer id', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    // Local customer exists with a known uuid + id.
    final custId = await db.insert('customers', {
      'uuid': 'cust-1', 'name': 'Ali', 'isSynced': 1, 'updatedAt': '2026-06-01', 'isDeleted': 0,
    });
    // Server sends a sale that references the customer by uuid.
    await repo.applyServerRow('sales', {
      'uuid': 'sale-1', 'invoiceNumber': 'INV-1', 'customerUuid': 'cust-1',
      'finalAmount': 1000, 'serverId': 50, 'updatedAt': '2026-06-09',
    });
    final sale = (await db.query('sales', where: 'uuid=?', whereArgs: ['sale-1'])).first;
    expect(sale['customerId'], custId, reason: 'FK remapped from uuid to local id');
    await db.close();
  });

  test('outbound buildPushPayload adds parent uuids', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    final custId = await db.insert('customers', {
      'uuid': 'cust-9', 'name': 'Sara', 'isSynced': 1, 'updatedAt': '2026-06-01', 'isDeleted': 0,
    });
    final saleRow = {'uuid': 'sale-9', 'invoiceNumber': 'INV-9', 'customerId': custId};
    final payload = await repo.buildPushPayload('sales', saleRow);
    expect(payload['customerUuid'], 'cust-9');
    await db.close();
  });

  test('server delete hard-removes a clean local row', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    await db.insert('categories', {
      'uuid': 'c4', 'name': 'X', 'isSynced': 1, 'updatedAt': '2026-06-01', 'isDeleted': 0,
    });
    await repo.applyServerDelete('categories', 'c4', '2026-06-09');
    final rows = await db.query('categories', where: 'uuid=?', whereArgs: ['c4']);
    expect(rows, isEmpty, reason: 'server delete removes the row');
    await db.close();
  });

  test('newer local pending edit survives a server delete', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    await db.insert('categories', {
      'uuid': 'c5', 'name': 'X', 'isSynced': 0, 'updatedAt': '2026-06-09T12:00:00Z', 'isDeleted': 0,
    });
    await repo.applyServerDelete('categories', 'c5', '2026-06-01T00:00:00Z');
    final rows = await db.query('categories', where: 'uuid=?', whereArgs: ['c5']);
    expect(rows.length, 1, reason: 'newer local edit not deleted');
    await db.close();
  });

  test('tombstoneAndDelete removes the row + records a tombstone to push', () async {
    final db = await openV5();
    final repo = SyncRepository(db);
    await db.insert('categories', {'uuid': 'u1', 'name': 'A', 'isSynced': 0, 'isDeleted': 0});
    await db.insert('categories', {'uuid': 'u2', 'name': 'B', 'isSynced': 1, 'isDeleted': 0});
    final delId = await db.insert('categories',
        {'uuid': 'u3', 'name': 'C', 'serverId': 42, 'isSynced': 1, 'isDeleted': 0});
    await repo.tombstoneAndDelete('categories', delId);

    // Row is gone from the table (UI read-path needs no filter).
    expect(await db.query('categories', where: 'uuid=?', whereArgs: ['u3']), isEmpty);
    // Pending upserts = only the unsynced live row.
    final ups = await repo.pendingUpserts('categories');
    expect(ups.map((r) => r['uuid']), ['u1']);
    // Tombstone recorded with the cached serverId for the push.
    final dels = await repo.pendingTombstones('categories');
    expect(dels.length, 1);
    expect(dels.first['rowUuid'], 'u3');
    expect(dels.first['serverId'], 42);
    await db.close();
  });
}
