import 'dart:io';

import 'package:assan_jewel/database/db_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Verifies the v4 → v5 SQLite migration is SAFE: it must add the sync columns
/// to every syncable table, preserve existing rows, and backfill uuid/updatedAt
/// /isDeleted — without losing data. This is the migration I cannot device-test,
/// so it is covered here with a real (ffi) SQLite engine.
void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  Future<String> tempPath() async {
    final dir = await Directory.systemTemp.createTemp('gold_mig_test');
    return p.join(dir.path, 'test.db');
  }

  Future<List<String>> columns(Database db, String table) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    return info.map((r) => r['name'] as String).toList();
  }

  Future<bool> tableExists(Database db, String name) async {
    final r = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [name],
    );
    return r.isNotEmpty;
  }

  test('v4 -> v5 migration adds sync columns and backfills existing rows', () async {
    final path = await tempPath();

    // 1) Create a realistic v4 database (no sync columns) and seed a row.
    var db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async => DatabaseService.buildBaseSchema(db),
      ),
    );
    await db.insert('categories', {
      'name': 'Rings',
      'description': 'Gold rings',
      'createdOn': '2026-01-01 10:00:00',
      'userId': 7,
      'isSynced': 1,
    });
    // A v4 categories table must NOT yet have a uuid column.
    expect(await columns(db, 'categories'), isNot(contains('uuid')));
    await db.close();

    // 2) Reopen at v5 — triggers the real onUpgrade path.
    db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onUpgrade: (db, oldV, newV) async {
          if (oldV < 5) await DatabaseService.applySyncColumns(db);
        },
      ),
    );

    // Columns added to a representative table.
    final cols = await columns(db, 'categories');
    expect(cols, containsAll(['uuid', 'isDeleted', 'deletedAt', 'updatedAt']));

    // Existing row preserved + backfilled.
    final rows = await db.query('categories');
    expect(rows.length, 1, reason: 'no data lost in migration');
    final row = rows.first;
    expect(row['name'], 'Rings');
    expect(row['uuid'], isNotNull);
    expect((row['uuid'] as String).length, 36);
    expect(row['updatedAt'], '2026-01-01 10:00:00'); // backfilled from createdOn
    expect(row['isDeleted'], 0);

    // Sync failure queue created.
    expect(await tableExists(db, 'sync_failures'), isTrue);

    // Every syncable table that exists at v5 got the columns. `branches` is
    // deliberately absent here — it is created by the v10 migration.
    final absent = <String>[];
    for (final t in DatabaseService.syncableTables) {
      if (!await tableExists(db, t)) {
        absent.add(t);
        continue;
      }
      expect(await columns(db, t), contains('uuid'),
          reason: '$t should have uuid after migration');
    }
    expect(absent, ['branches'],
        reason: 'only the v10 branches table may be missing from a v5 schema');

    await db.close();
    await File(path).parent.delete(recursive: true);
  });

  test('fresh v5 create includes sync columns on all syncable tables', () async {
    final path = await tempPath();
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );
    final absent = <String>[];
    for (final t in DatabaseService.syncableTables) {
      if (!await tableExists(db, t)) {
        absent.add(t);
        continue;
      }
      final cols = await columns(db, t);
      expect(cols, containsAll(['uuid', 'isDeleted', 'deletedAt', 'updatedAt']),
          reason: '$t missing sync columns on fresh create');
    }
    expect(absent, ['branches'],
        reason: 'only the v10 branches table may be missing from a v5 schema');
    expect(await tableExists(db, 'sync_failures'), isTrue);
    await db.close();
    await File(path).parent.delete(recursive: true);
  });


  test('v6 -> v7 migration adds the gold-calc columns and backfills weights',
      () async {
    final path = await tempPath();

    // 1) A realistic pre-v7 database: base schema + sync columns, holding
    //    a sale line written before the per-line breakdown existed.
    var db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );
    await db.insert('sale_items', {
      'saleId': 1,
      'itemId': 4,
      'weight': 12.5,
      'makingCharge': 2000,
      'stonePrice': 0,
      'price': 60000,
      'quantity': 1,
      'createdOn': '2026-01-01 10:00:00',
      'userId': 7,
      'isSynced': 1,
    });
    expect(await columns(db, 'sale_items'), isNot(contains('ratePerGram')));
    expect(await columns(db, 'old_gold_purchases'), isNot(contains('purity')));
    await db.close();

    // 2) Reopen at v7 — runs the real onUpgrade path.
    db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onUpgrade: (db, oldV, newV) async {
          if (oldV < 7) await DatabaseService.applyGoldCalcColumns(db);
        },
      ),
    );

    expect(
      await columns(db, 'sale_items'),
      containsAll([
        'purity',
        'ratePerGram',
        'netWeight',
        'wastageGrams',
        'totalWeight',
        'goldValue',
      ]),
    );
    expect(await columns(db, 'jewellery_items'), contains('wastageGrams'));
    expect(
      await columns(db, 'sales'),
      containsAll(['goldRate24k', 'goldRateUsed']),
    );
    expect(
      await columns(db, 'old_gold_purchases'),
      containsAll(['purity', 'weightUnit']),
    );

    // The legacy row survives and its weight is carried into the new
    // columns, so an old invoice still prints a weight instead of "0 g".
    final rows = await db.query('sale_items');
    expect(rows.length, 1, reason: 'no data lost in migration');
    expect(rows.first['price'], 60000);
    expect(rows.first['netWeight'], 12.5);
    expect(rows.first['totalWeight'], 12.5);

    await db.close();
  });

  test('applyGoldCalcColumns is idempotent', () async {
    final path = await tempPath();
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applyGoldCalcColumns(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );

    // Running it a second time (fresh install path plus a stray upgrade)
    // must not throw on the duplicate columns.
    await DatabaseService.applyGoldCalcColumns(db);
    expect(await columns(db, 'sale_items'), contains('ratePerGram'));
    await db.close();
  });


  test('v6 -> v7 recovers NULL sale dates from their payments', () async {
    final path = await tempPath();

    var db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );

    // A sale saved the way the app used to save them: no createdOn.
    final paidSaleId = await db.insert('sales', {
      'invoiceNumber': 'INV-1',
      'customerId': 3,
      'totalAmount': 5000,
      'finalAmount': 5000,
      'paymentStatus': 'Paid',
      'userId': 7,
    });
    await db.insert('payments', {
      'saleId': paidSaleId,
      'amount': 5000,
      'method': 'cash',
      'paymentDate': '2026-02-14T11:30:00.000',
      'userId': 7,
    });
    await db.insert('sale_items', {
      'saleId': paidSaleId,
      'itemId': 9,
      'weight': 5,
      'price': 5000,
      'quantity': 1,
      'userId': 7,
    });

    // A sale with no payment at all has nothing to recover from.
    final unpaidSaleId = await db.insert('sales', {
      'invoiceNumber': 'INV-2',
      'totalAmount': 2000,
      'finalAmount': 2000,
      'paymentStatus': 'Pending',
      'userId': 7,
    });
    await db.close();

    db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onUpgrade: (db, oldV, newV) async {
          if (oldV < 7) await DatabaseService.applyGoldCalcColumns(db);
        },
      ),
    );

    final paid = (await db.query('sales',
            where: 'id = ?', whereArgs: [paidSaleId]))
        .first;
    expect(
      paid['createdOn'],
      '2026-02-14T11:30:00.000',
      reason: "the sale inherits its earliest payment's date",
    );

    // The line item picks up the recovered sale date.
    final line = (await db.query('sale_items',
            where: 'saleId = ?', whereArgs: [paidSaleId]))
        .first;
    expect(line['createdOn'], '2026-02-14T11:30:00.000');

    // Nothing is invented for a sale with no dated payment.
    final unpaid = (await db.query('sales',
            where: 'id = ?', whereArgs: [unpaidSaleId]))
        .first;
    expect(unpaid['createdOn'], isNull);

    await db.close();
  });
}
