import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/models/setting_model.dart';
import 'package:sqflite/sqflite.dart';

// class LocalSettingsService {
//   static final LocalSettingsService _instance =
//       LocalSettingsService._internal();

//   factory LocalSettingsService() => _instance;
//   LocalSettingsService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// ===============================
//   /// GET SETTINGS
//   /// ===============================
//   Future<SettingsModel?> getSettings(int userId) async {
//     final result = await _db.query(
//       'settings',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       limit: 1,
//     );

//     if (result.isNotEmpty) {
//       return SettingsModel.fromJson(result.first);
//     }

//     return null;
//   }

//   /// ===============================
//   /// CREATE SETTINGS
//   /// ===============================
//   Future<int> createSettings(SettingsModel settings) async {
//     final data = settings.toJson();
//     data['isSynced'] = 0;

//     return await _db.insert('settings', data);
//   }

//   /// ===============================
//   /// UPDATE SETTINGS
//   /// ===============================
//   Future<int> updateSettings(SettingsModel settings) async {
//     final data = settings.toJson();

//     data.remove('id');
//     data['isSynced'] = 0;

//     return await _db.update(
//       'settings',
//       data,
//       where: 'id = ?',
//       whereArgs: [settings.id],
//     );
//   }

//   /// ===============================
//   /// UPDATE SYNC STATUS
//   /// ===============================
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'settings',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ===============================
//   /// UPDATE SERVER ID
//   /// ===============================
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'settings',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ===============================
//   /// GET UNSYNCED
//   /// ===============================
//   Future<List<SettingsModel>> getUnsynced(int userId) async {
//     final result = await _db.query(
//       'settings',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => SettingsModel.fromJson(e)).toList();
//   }
// }


class LocalSettingsService {
  static final LocalSettingsService _instance =
      LocalSettingsService._internal();

  factory LocalSettingsService() => _instance;
  LocalSettingsService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// ===============================
  /// GET SETTINGS (GLOBAL - NO USER)
  /// ===============================
  Future<SettingsModel?> getSettings() async {
    final result = await _db.query(
      'settings',
      limit: 1,
    );

    if (result.isNotEmpty) {
      return SettingsModel.fromJson(result.first);
    }

    return null;
  }

  /// ===============================
  /// CREATE SETTINGS
  /// ===============================
  Future<int> createSettings(SettingsModel settings) async {
    final data = settings.toJson();

    // Remove userId if exists
    data.remove('userId');

    data['isSynced'] = 0;

    return await _db.insert('settings', data);
  }

  /// ===============================
  /// UPDATE SETTINGS
  /// ===============================
  Future<int> updateSettings(SettingsModel settings) async {
    final data = settings.toJson();

    data.remove('id');
    data.remove('userId'); // ensure no user separation
    data['isSynced'] = 0;

    return await _db.update(
      'settings',
      data,
      where: 'id = ?',
      whereArgs: [settings.id],
    );
  }

  /// ===============================
  /// UPDATE SYNC STATUS
  /// ===============================
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'settings',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ===============================
  /// UPDATE SERVER ID
  /// ===============================
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'settings',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ===============================
  /// GET UNSYNCED (GLOBAL)
  /// ===============================
  Future<List<SettingsModel>> getUnsynced() async {
    final result = await _db.query(
      'settings',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => SettingsModel.fromJson(e)).toList();
  }
}