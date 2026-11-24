
// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/category_model.dart';

// class LocalCategoryService {
//   static final LocalCategoryService _instance =
//       LocalCategoryService._internal();

//   factory LocalCategoryService() => _instance;

//   LocalCategoryService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// CREATE CATEGORY
//   Future<int> createCategory(CategoryModel category) async {
//     return await _db.insert(
//       'categories',
//       category.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// GET ALL CATEGORIES
//   Future<List<CategoryModel>> getCategories(int userId) async {
//     final result = await _db.query(
//       'categories',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => CategoryModel.fromJson(e)).toList();
//   }

//   /// GET CATEGORY BY ID
//   Future<CategoryModel?> getCategoryById(int id, int userId) async {
//     final result = await _db.query(
//       'categories',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return CategoryModel.fromJson(result.first);
//   }

//   /// UPDATE CATEGORY
//   Future<int> updateCategory(CategoryModel category) async {
//     final map = category.toJson();

//     map.remove('id');

//     return await _db.update(
//       'categories',
//       map,
//       where: 'id = ?',
//       whereArgs: [category.id],
//     );
//   }

//   /// DELETE CATEGORY
//   Future<int> deleteCategory(int id) async {
//     return await _db.delete('categories', where: 'id = ?', whereArgs: [id]);
//   }

//   /// SEARCH CATEGORY
//   Future<List<CategoryModel>> searchCategories(String keyword, int userId) async {
//     final result = await _db.query(
//       'categories',
//       where: 'name LIKE ? AND userId = ?',
//       whereArgs: ['%$keyword%', userId],
//     );

//     return result.map((e) => CategoryModel.fromJson(e)).toList();
//   }

//   /// UNSYNCED CATEGORIES
//   Future<List<CategoryModel>> getUnsyncedCategories(int userId) async {
//     final result = await _db.query(
//       'categories',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => CategoryModel.fromJson(e)).toList();
//   }

//   /// UPDATE SERVER ID
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'categories',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// UPDATE SYNC STATUS
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'categories',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }

import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/category_model.dart';

class LocalCategoryService {
  static final LocalCategoryService _instance =
      LocalCategoryService._internal();

  factory LocalCategoryService() => _instance;

  LocalCategoryService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// CREATE CATEGORY
  Future<int> createCategory(CategoryModel category) async {
    final data = category.toJson();

    // Remove userId if exists
    data.remove('userId');

    return await _db.insert(
      'categories',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL CATEGORIES (GLOBAL)
  Future<List<CategoryModel>> getCategories() async {
    final result = await _db.query(
      'categories',
      orderBy: 'id DESC',
    );

    return result.map((e) => CategoryModel.fromJson(e)).toList();
  }

  /// GET CATEGORY BY ID
  Future<CategoryModel?> getCategoryById(int id) async {
    final result = await _db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return CategoryModel.fromJson(result.first);
  }

  /// UPDATE CATEGORY
  Future<int> updateCategory(CategoryModel category) async {
    final map = category.toJson();

    map.remove('id');
    map.remove('userId'); // ensure no user separation

    return await _db.update(
      'categories',
      map,
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// Live (not soft-deleted) jewellery items that reference this category.
  Future<int> countItemsInCategory(int id) async {
    final r = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM jewellery_items '
      'WHERE categoryId = ? AND COALESCE(isDeleted, 0) = 0',
      [id],
    );
    return (r.first['c'] as int?) ?? 0;
  }

  /// DELETE CATEGORY
  Future<int> deleteCategory(int id) async {
    await SyncRepository.recordTombstoneById('categories', id);
    return await _db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// SEARCH CATEGORY (GLOBAL)
  Future<List<CategoryModel>> searchCategories(String keyword) async {
    final result = await _db.query(
      'categories',
      where: 'name LIKE ?',
      whereArgs: ['%$keyword%'],
    );

    return result.map((e) => CategoryModel.fromJson(e)).toList();
  }

  /// UNSYNCED CATEGORIES (GLOBAL)
  Future<List<CategoryModel>> getUnsyncedCategories() async {
    final result = await _db.query(
      'categories',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => CategoryModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'categories',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'categories',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
