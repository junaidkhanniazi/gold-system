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

    // Every syncable table got the columns.
    for (final t in DatabaseService.syncableTables) {
      expect(await columns(db, t), contains('uuid'),
          reason: '$t should have uuid after migration');
    }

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
    for (final t in DatabaseService.syncableTables) {
      final cols = await columns(db, t);
      expect(cols, containsAll(['uuid', 'isDeleted', 'deletedAt', 'updatedAt']),
          reason: '$t missing sync columns on fresh create');
    }
    expect(await tableExists(db, 'sync_failures'), isTrue);
    await db.close();
    await File(path).parent.delete(recursive: true);
  });
}
