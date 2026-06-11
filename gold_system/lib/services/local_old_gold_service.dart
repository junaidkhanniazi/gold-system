// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/old_gold_purchase_model.dart';

// class LocalOldGoldService {
//   static final LocalOldGoldService _instance = LocalOldGoldService._internal();

//   factory LocalOldGoldService() => _instance;

//   LocalOldGoldService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// ================= CREATE PURCHASE =================
//   Future<int> createPurchase(OldGoldPurchaseModel purchase) async {
//     final map = purchase.toJson();
//     map.remove('id');

//     final id = await _db.insert(
//       'old_gold_purchases',
//       map,
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );

//     return id;
//   }

//   /// ================= GET ALL PURCHASES =================
//   Future<List<OldGoldPurchaseModel>> getPurchases(int userId) async {
//     final result = await _db.query(
//       'old_gold_purchases',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => OldGoldPurchaseModel.fromJson(e)).toList();
//   }

//   /// ================= GET PURCHASE BY ID =================
//   Future<OldGoldPurchaseModel?> getPurchaseById(int id, int userId) async {
//     final result = await _db.query(
//       'old_gold_purchases',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return OldGoldPurchaseModel.fromJson(result.first);
//   }

//   /// ================= UPDATE PURCHASE =================
//   Future<void> updatePurchase(OldGoldPurchaseModel purchase) async {
//     await _db.update(
//       'old_gold_purchases',
//       purchase.toJson(),
//       where: 'id = ?',
//       whereArgs: [purchase.id],
//     );
//   }

//   /// ================= DELETE PURCHASE =================
//   Future<void> deletePurchase(int id) async {
//     await _db.delete('old_gold_purchases', where: 'id = ?', whereArgs: [id]);
//   }

//   /// ================= UNSYNCED PURCHASES =================
//   Future<List<OldGoldPurchaseModel>> getUnsyncedPurchases(int userId) async {
//     final result = await _db.query(
//       'old_gold_purchases',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => OldGoldPurchaseModel.fromJson(e)).toList();
//   }

//   /// ================= UPDATE SERVER ID =================
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'old_gold_purchases',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ================= UPDATE SYNC STATUS =================
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'old_gold_purchases',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }


import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/old_gold_purchase_model.dart';

class LocalOldGoldService {
  static final LocalOldGoldService _instance = LocalOldGoldService._internal();

  factory LocalOldGoldService() => _instance;

  LocalOldGoldService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// ================= CREATE PURCHASE =================
  Future<int> createPurchase(OldGoldPurchaseModel purchase) async {
    final map = purchase.toJson();

    map.remove('id');
    map.remove('userId');
    map['isSynced'] = 0;

    final id = await _db.insert(
      'old_gold_purchases',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return id;
  }

  /// ================= GET ALL PURCHASES (GLOBAL) =================
  Future<List<OldGoldPurchaseModel>> getPurchases() async {
    final result = await _db.query(
      'old_gold_purchases',
      orderBy: 'id DESC',
    );

    return result.map((e) => OldGoldPurchaseModel.fromJson(e)).toList();
  }

  /// ================= GET PURCHASE BY ID =================
  Future<OldGoldPurchaseModel?> getPurchaseById(int id) async {
    final result = await _db.query(
      'old_gold_purchases',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return OldGoldPurchaseModel.fromJson(result.first);
  }

  /// ================= UPDATE PURCHASE =================
  Future<void> updatePurchase(OldGoldPurchaseModel purchase) async {
    final map = purchase.toJson();

    map.remove('userId');
    map['isSynced'] = 0;

    await _db.update(
      'old_gold_purchases',
      map,
      where: 'id = ?',
      whereArgs: [purchase.id],
    );
  }

  /// ================= DELETE PURCHASE =================
  Future<void> deletePurchase(int id) async {
    await SyncRepository.recordTombstoneById('old_gold_purchases', id);
    await _db.delete(
      'old_gold_purchases',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= UNSYNCED PURCHASES (GLOBAL) =================
  Future<List<OldGoldPurchaseModel>> getUnsyncedPurchases() async {
    final result = await _db.query(
      'old_gold_purchases',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => OldGoldPurchaseModel.fromJson(e)).toList();
  }

  /// ================= UPDATE SERVER ID =================
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'old_gold_purchases',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= UPDATE SYNC STATUS =================
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'old_gold_purchases',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
