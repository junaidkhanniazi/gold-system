// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/karigar_model.dart';

// class LocalKarigarService {
//   static final LocalKarigarService _instance = LocalKarigarService._internal();

//   factory LocalKarigarService() => _instance;

//   LocalKarigarService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// CREATE KARIGAR
//   Future<int> createKarigar(KarigarModel karigar) async {
//     return await _db.insert(
//       'karigars',
//       karigar.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// GET ALL KARIGARS
//   Future<List<KarigarModel>> getKarigars(int userId) async {
//     final result = await _db.query(
//       'karigars',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => KarigarModel.fromJson(e)).toList();
//   }

//   /// GET KARIGAR BY ID
//   Future<KarigarModel?> getKarigarById(int id, int userId) async {
//     final result = await _db.query(
//       'karigars',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return KarigarModel.fromJson(result.first);
//   }

//   /// UPDATE KARIGAR
//   Future<int> updateKarigar(KarigarModel karigar) async {
//     final map = karigar.toJson();

//     map.remove('id');

//     return await _db.update(
//       'karigars',
//       map,
//       where: 'id = ?',
//       whereArgs: [karigar.id],
//     );
//   }

//   /// DELETE KARIGAR
//   Future<int> deleteKarigar(int id) async {
//     return await _db.delete('karigars', where: 'id = ?', whereArgs: [id]);
//   }

//   /// SEARCH KARIGAR
//   Future<List<KarigarModel>> searchKarigars(String keyword, int userId) async {
//     final result = await _db.query(
//       'karigars',
//       where: 'name LIKE ? AND userId = ?',
//       whereArgs: ['%$keyword%', userId],
//     );

//     return result.map((e) => KarigarModel.fromJson(e)).toList();
//   }

//   /// UNSYNCED KARIGARS
//   Future<List<KarigarModel>> getUnsyncedKarigars(int userId) async {
//     final result = await _db.query(
//       'karigars',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => KarigarModel.fromJson(e)).toList();
//   }

//   /// UPDATE SERVER ID
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'karigars',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// UPDATE SYNC STATUS
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'karigars',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }


import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/karigar_model.dart';

class LocalKarigarService {
  static final LocalKarigarService _instance = LocalKarigarService._internal();

  factory LocalKarigarService() => _instance;

  LocalKarigarService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// CREATE KARIGAR
  Future<int> createKarigar(KarigarModel karigar) async {
    final data = karigar.toJson();

    // Remove userId if exists
    data.remove('userId');

    return await _db.insert(
      'karigars',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL KARIGARS (GLOBAL)
  Future<List<KarigarModel>> getKarigars() async {
    final result = await _db.query(
      'karigars',
      orderBy: 'id DESC',
    );

    return result.map((e) => KarigarModel.fromJson(e)).toList();
  }

  /// GET KARIGAR BY ID
  Future<KarigarModel?> getKarigarById(int id) async {
    final result = await _db.query(
      'karigars',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return KarigarModel.fromJson(result.first);
  }

  /// UPDATE KARIGAR
  Future<int> updateKarigar(KarigarModel karigar) async {
    final map = karigar.toJson();

    map.remove('id');
    map.remove('userId'); // ensure no user separation

    return await _db.update(
      'karigars',
      map,
      where: 'id = ?',
      whereArgs: [karigar.id],
    );
  }

  /// DELETE KARIGAR
  Future<int> deleteKarigar(int id) async {
    await SyncRepository.recordTombstoneById('karigars', id);
    return await _db.delete(
      'karigars',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// SEARCH KARIGAR (GLOBAL)
  Future<List<KarigarModel>> searchKarigars(String keyword) async {
    final result = await _db.query(
      'karigars',
      where: 'name LIKE ?',
      whereArgs: ['%$keyword%'],
    );

    return result.map((e) => KarigarModel.fromJson(e)).toList();
  }

  /// UNSYNCED KARIGARS (GLOBAL)
  Future<List<KarigarModel>> getUnsyncedKarigars() async {
    final result = await _db.query(
      'karigars',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => KarigarModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'karigars',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'karigars',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
