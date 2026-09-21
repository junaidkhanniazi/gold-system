// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import '../models/gold_rate_model.dart';

// class LocalGoldRateService {
//   static final LocalGoldRateService _instance =
//       LocalGoldRateService._internal();

//   factory LocalGoldRateService() => _instance;

//   LocalGoldRateService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// CREATE RATE
//   Future<int> createRate(GoldRateModel rate) async {
//     return await _db.insert(
//       'gold_rates',
//       rate.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// GET ALL
//   Future<List<GoldRateModel>> getRates(int userId) async {
//     final result = await _db.query(
//       'gold_rates',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => GoldRateModel.fromJson(e)).toList();
//   }

//   /// GET BY ID
//   Future<GoldRateModel?> getRateById(int id, int userId) async {
//     final result = await _db.query(
//       'gold_rates',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return GoldRateModel.fromJson(result.first);
//   }

//   /// UPDATE
//   Future<int> updateRate(GoldRateModel rate) async {
//     final map = rate.toJson();
//     map.remove('id');

//     return await _db.update(
//       'gold_rates',
//       map,
//       where: 'id = ?',
//       whereArgs: [rate.id],
//     );
//   }

//   /// DELETE
//   Future<int> deleteRate(int id) async {
//     return await _db.delete('gold_rates', where: 'id = ?', whereArgs: [id]);
//   }

//   /// UNSYNCED
//   Future<List<GoldRateModel>> getUnsyncedRates(int userId) async {
//     final result = await _db.query(
//       'gold_rates',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => GoldRateModel.fromJson(e)).toList();
//   }

//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'gold_rates',
//       {"serverId": serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'gold_rates',
//       {"isSynced": status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }

import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import '../models/gold_rate_model.dart';

class LocalGoldRateService {
  static final LocalGoldRateService _instance =
      LocalGoldRateService._internal();

  factory LocalGoldRateService() => _instance;

  LocalGoldRateService._internal();

  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    _db = await DatabaseService().database;
    return _db!;
  }

  Future<void> init() async {
    await _database;
  }

  /// CREATE RATE
  Future<int> createRate(GoldRateModel rate) async {
    final db = await _database;
    final data = rate.toJson();

    data.remove('userId');
    data['isSynced'] = 0;

    return await db.insert(
      'gold_rates',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL (GLOBAL)
  Future<List<GoldRateModel>> getRates() async {
    final db = await _database;
    final result = await db.query(
      'gold_rates',
      orderBy: 'id DESC',
    );

    return result.map((e) => GoldRateModel.fromJson(e)).toList();
  }

  /// GET BY ID
  Future<GoldRateModel?> getRateById(int id) async {
    final db = await _database;
    final result = await db.query(
      'gold_rates',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return GoldRateModel.fromJson(result.first);
  }

  /// UPDATE
  Future<int> updateRate(GoldRateModel rate) async {
    final db = await _database;
    final map = rate.toJson();

    map.remove('id');
    map.remove('userId');
    map['isSynced'] = 0;

    return await db.update(
      'gold_rates',
      map,
      where: 'id = ?',
      whereArgs: [rate.id],
    );
  }

  /// DELETE
  Future<int> deleteRate(int id) async {
    final db = await _database;
    await SyncRepository.recordTombstoneById('gold_rates', id);
    return await db.delete(
      'gold_rates',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UNSYNCED (GLOBAL)
  Future<List<GoldRateModel>> getUnsyncedRates() async {
    final db = await _database;
    final result = await db.query(
      'gold_rates',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => GoldRateModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    final db = await _database;
    await db.update(
      'gold_rates',
      {"serverId": serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _database;
    await db.update(
      'gold_rates',
      {"isSynced": status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
