// import 'package:assan_jewel/models/inventory_log_model.dart';
// import 'package:assan_jewel/models/jewellery_image_model.dart';
// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/jewellery_item_model.dart';

// class LocalInventoryService {
//   static final LocalInventoryService _instance =
//       LocalInventoryService._internal();

//   factory LocalInventoryService() => _instance;

//   LocalInventoryService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// ================= CREATE ITEM =================
//   Future<int> createItem(JewelleryItemModel item) async {
//     return await _db.insert(
//       'jewellery_items',
//       item.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// ================= GET ALL ITEMS =================
//   Future<List<JewelleryItemModel>> getItems(int userId) async {
//     final result = await _db.query(
//       'jewellery_items',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
//   }

//   /// ================= GET ITEM BY ID =================
//   Future<JewelleryItemModel?> getItemById(int id, int userId) async {
//     final result = await _db.query(
//       'jewellery_items',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return JewelleryItemModel.fromJson(result.first);
//   }

//   /// ================= UPDATE ITEM =================
//   Future<int> updateItem(JewelleryItemModel item) async {
//     final map = item.toJson();

//     map.remove('id');

//     return await _db.update(
//       'jewellery_items',
//       map,
//       where: 'id = ?',
//       whereArgs: [item.id],
//     );
//   }

//   /// ================= DELETE ITEM =================
//   Future<int> deleteItem(int id) async {
//     return await _db.delete('jewellery_items', where: 'id = ?', whereArgs: [id]);
//   }

//   /// ================= SEARCH ITEMS =================
//   Future<List<JewelleryItemModel>> searchItems(String keyword, int userId) async {
//     final result = await _db.query(
//       'jewellery_items',
//       where: '(name LIKE ? OR barcode LIKE ? OR tagNumber LIKE ?) AND userId = ?',
//       whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%', userId],
//     );

//     return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
//   }

//   /// ================= UNSYNCED ITEMS =================
//   Future<List<JewelleryItemModel>> getUnsyncedItems(int userId) async {
//     final result = await _db.query(
//       'jewellery_items',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
//   }

//   /// ================= UPDATE SERVER ID =================
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'jewellery_items',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ================= UPDATE SYNC STATUS =================
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'jewellery_items',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ================= ADD IMAGE =================
//   Future<int> addImage(JewelleryImageModel image) async {
//     return await _db.insert(
//       'jewellery_images',
//       image.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// ================= GET ITEM IMAGES =================
//   Future<List<JewelleryImageModel>> getItemImages(int itemId) async {
//     final result = await _db.query(
//       'jewellery_images',
//       where: 'itemId = ?',
//       whereArgs: [itemId],
//     );

//     return result.map((e) => JewelleryImageModel.fromJson(e)).toList();
//   }

//   /// ================= DELETE IMAGE =================
//   Future<int> deleteImage(int id) async {
//     return await _db.delete('jewellery_images', where: 'id = ?', whereArgs: [id]);
//   }

//   Future<List<JewelleryImageModel>> getUnsyncedImages(int userId) async {
//     final result = await _db.query(
//       'jewellery_images',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => JewelleryImageModel.fromJson(e)).toList();
//   }

//   Future<void> updateImageSyncStatus(int id, int status) async {
//     await _db.update(
//       'jewellery_images',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   Future<void> updateImageServerId(int id, int serverId) async {
//     await _db.update(
//       'jewellery_images',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   Future<int> createLog(InventoryLogModel log) async {
//     return await _db.insert(
//       'inventory_logs',
//       log.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   Future<List<InventoryLogModel>> getItemLogs(int itemId, int userId) async {
//     final result = await _db.query(
//       'inventory_logs',
//       where: 'itemId = ? AND userId = ?',
//       whereArgs: [itemId, userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => InventoryLogModel.fromJson(e)).toList();
//   }

//   Future<List<InventoryLogModel>> getLogs(int userId) async {
//     final result = await _db.query(
//       'inventory_logs',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => InventoryLogModel.fromJson(e)).toList();
//   }

//   Future<List<InventoryLogModel>> getUnsyncedLogs(int userId) async {
//     final result = await _db.query(
//       'inventory_logs',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => InventoryLogModel.fromJson(e)).toList();
//   }

//   Future<void> updateLogSyncStatus(int id, int status) async {
//     await _db.update(
//       'inventory_logs',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }


import 'package:assan_jewel/models/inventory_log_model.dart';
import 'package:assan_jewel/models/jewellery_image_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/jewellery_item_model.dart';

class LocalInventoryService {
  static final LocalInventoryService _instance =
      LocalInventoryService._internal();

  factory LocalInventoryService() => _instance;

  LocalInventoryService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// ================= CREATE ITEM =================
  Future<int> createItem(JewelleryItemModel item) async {
    return await _db.insert(
      'jewellery_items',
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// ================= GET ALL ITEMS =================
  Future<List<JewelleryItemModel>> getItems() async {
    final result = await _db.query(
      'jewellery_items',
      orderBy: 'id DESC',
    );

    return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
  }

  /// ================= GET ITEM BY ID =================
  Future<JewelleryItemModel?> getItemById(int id) async {
    final result = await _db.query(
      'jewellery_items',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return JewelleryItemModel.fromJson(result.first);
  }

  /// ================= UPDATE ITEM =================
  Future<int> updateItem(JewelleryItemModel item) async {
    final map = item.toJson();

    map.remove('id');

    return await _db.update(
      'jewellery_items',
      map,
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// ================= DELETE ITEM =================
  Future<int> deleteItem(int id) async {
    await SyncRepository.recordTombstoneById('jewellery_items', id);
    return await _db.delete(
      'jewellery_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= SEARCH ITEMS =================
  Future<List<JewelleryItemModel>> searchItems(String keyword) async {
    final result = await _db.query(
      'jewellery_items',
      where: '(name LIKE ? OR barcode LIKE ? OR tagNumber LIKE ?)',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
    );

    return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
  }

  /// ================= UNSYNCED ITEMS =================
  Future<List<JewelleryItemModel>> getUnsyncedItems() async {
    final result = await _db.query(
      'jewellery_items',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => JewelleryItemModel.fromJson(e)).toList();
  }

  /// ================= UPDATE SERVER ID =================
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'jewellery_items',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= UPDATE SYNC STATUS =================
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'jewellery_items',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= ADD IMAGE =================
  Future<int> addImage(JewelleryImageModel image) async {
    return await _db.insert(
      'jewellery_images',
      image.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// ================= GET ITEM IMAGES =================
  Future<List<JewelleryImageModel>> getItemImages(int itemId) async {
    final result = await _db.query(
      'jewellery_images',
      where: 'itemId = ?',
      whereArgs: [itemId],
    );

    return result.map((e) => JewelleryImageModel.fromJson(e)).toList();
  }

  /// ================= DELETE IMAGE =================
  Future<int> deleteImage(int id) async {
    return await _db.delete(
      'jewellery_images',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<JewelleryImageModel>> getUnsyncedImages() async {
    final result = await _db.query(
      'jewellery_images',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => JewelleryImageModel.fromJson(e)).toList();
  }

  Future<void> updateImageSyncStatus(int id, int status) async {
    await _db.update(
      'jewellery_images',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateImageServerId(int id, int serverId) async {
    await _db.update(
      'jewellery_images',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ================= LOGS =================

  Future<int> createLog(InventoryLogModel log) async {
    return await _db.insert(
      'inventory_logs',
      log.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<InventoryLogModel>> getItemLogs(int itemId) async {
    final result = await _db.query(
      'inventory_logs',
      where: 'itemId = ?',
      whereArgs: [itemId],
      orderBy: 'id DESC',
    );

    return result.map((e) => InventoryLogModel.fromJson(e)).toList();
  }

  Future<List<InventoryLogModel>> getLogs() async {
    final result = await _db.query(
      'inventory_logs',
      orderBy: 'id DESC',
    );

    return result.map((e) => InventoryLogModel.fromJson(e)).toList();
  }

  Future<List<InventoryLogModel>> getUnsyncedLogs() async {
    final result = await _db.query(
      'inventory_logs',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => InventoryLogModel.fromJson(e)).toList();
  }

  Future<void> updateLogSyncStatus(int id, int status) async {
    await _db.update(
      'inventory_logs',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}