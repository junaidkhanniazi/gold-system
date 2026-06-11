// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/exchange_model.dart';

// class LocalExchangeService {
//   static final LocalExchangeService _instance =
//       LocalExchangeService._internal();

//   factory LocalExchangeService() => _instance;

//   LocalExchangeService._internal();

//   late Database _db;

//   /// ==============================
//   /// INIT
//   /// ==============================
//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// ==============================
//   /// CREATE EXCHANGE
//   /// ==============================
//   Future<int> createExchange(ExchangeModel exchange) async {
//     final map = exchange.toJson();
//     map.remove('id');

//     final id = await _db.insert(
//       'exchanges',
//       map,
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );

//     return id;
//   }

//   /// ==============================
//   /// UPDATE EXCHANGE
//   /// ==============================
//   Future<void> updateExchange(ExchangeModel exchange) async {
//     final map = exchange.toJson();
//     map.remove('id');

//     /// mark unsynced because it changed locally
//     map['isSynced'] = 0;

//     await _db.update(
//       'exchanges',
//       map,
//       where: 'id = ?',
//       whereArgs: [exchange.id],
//     );
//   }

//   /// ==============================
//   /// GET ALL EXCHANGES
//   /// ==============================
//   Future<List<ExchangeModel>> getExchanges(int userId) async {
//     final result = await _db.query(
//       'exchanges',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => ExchangeModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// GET EXCHANGE BY ID
//   /// ==============================
//   Future<ExchangeModel?> getExchangeById(int id, int userId) async {
//     final result = await _db.query(
//       'exchanges',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return ExchangeModel.fromJson(result.first);
//   }

//   /// ==============================
//   /// DELETE EXCHANGE
//   /// ==============================
//   Future<void> deleteExchange(int id) async {
//     await _db.delete('exchanges', where: 'id = ?', whereArgs: [id]);
//   }

//   /// ==============================
//   /// GET UNSYNCED EXCHANGES
//   /// ==============================
//   Future<List<ExchangeModel>> getUnsyncedExchanges(int userId) async {
//     final result = await _db.query(
//       'exchanges',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => ExchangeModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// UPDATE SERVER ID
//   /// ==============================
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'exchanges',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ==============================
//   /// UPDATE SYNC STATUS
//   /// ==============================
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'exchanges',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }


import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/exchange_model.dart';

class LocalExchangeService {
  static final LocalExchangeService _instance =
      LocalExchangeService._internal();

  factory LocalExchangeService() => _instance;

  LocalExchangeService._internal();

  late Database _db;

  /// ==============================
  /// INIT
  /// ==============================
  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// ==============================
  /// CREATE EXCHANGE
  /// ==============================
  Future<int> createExchange(ExchangeModel exchange) async {
    final map = exchange.toJson();

    map.remove('id');
    map.remove('userId'); // remove user-based logic
    map['isSynced'] = 0; // mark unsynced

    final id = await _db.insert(
      'exchanges',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return id;
  }

  /// ==============================
  /// UPDATE EXCHANGE
  /// ==============================
  Future<void> updateExchange(ExchangeModel exchange) async {
    final map = exchange.toJson();

    map.remove('id');
    map.remove('userId');
    map['isSynced'] = 0;

    await _db.update(
      'exchanges',
      map,
      where: 'id = ?',
      whereArgs: [exchange.id],
    );
  }

  /// ==============================
  /// GET ALL EXCHANGES (GLOBAL)
  /// ==============================
  Future<List<ExchangeModel>> getExchanges() async {
    final result = await _db.query(
      'exchanges',
      orderBy: 'id DESC',
    );

    return result.map((e) => ExchangeModel.fromJson(e)).toList();
  }

  /// ==============================
  /// GET EXCHANGE BY ID
  /// ==============================
  Future<ExchangeModel?> getExchangeById(int id) async {
    final result = await _db.query(
      'exchanges',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return ExchangeModel.fromJson(result.first);
  }

  /// ==============================
  /// DELETE EXCHANGE
  /// ==============================
  Future<void> deleteExchange(int id) async {
    await SyncRepository.recordTombstoneById('exchanges', id);
    await _db.delete(
      'exchanges',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ==============================
  /// GET UNSYNCED EXCHANGES (GLOBAL)
  /// ==============================
  Future<List<ExchangeModel>> getUnsyncedExchanges() async {
    final result = await _db.query(
      'exchanges',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => ExchangeModel.fromJson(e)).toList();
  }

  /// ==============================
  /// UPDATE SERVER ID
  /// ==============================
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'exchanges',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ==============================
  /// UPDATE SYNC STATUS
  /// ==============================
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'exchanges',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
