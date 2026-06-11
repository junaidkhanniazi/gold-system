import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/repair_model.dart';

class LocalRepairService {
  static final LocalRepairService _instance = LocalRepairService._internal();

  factory LocalRepairService() => _instance;

  LocalRepairService._internal();

  // ✅ FIX: late Database _db + init() hataya
  // Lazy getter auto-initialize karta hai — init() call ki zaroorat nahi
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    _db = await DatabaseService().database;
    return _db!;
  }

  /// CREATE REPAIR
  Future<int> createRepair(RepairModel repair) async {
    final db = await _database;
    final data = repair.toJson();

    // Remove userId if exists
    data.remove('userId');

    return await db.insert(
      'repairs',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL REPAIRS (GLOBAL)
  Future<List<RepairModel>> getRepairs() async {
    final db = await _database;
    final result = await db.query('repairs', orderBy: 'id DESC');

    return result.map((e) => RepairModel.fromJson(e)).toList();
  }

  /// GET REPAIR BY ID
  Future<RepairModel?> getRepairById(int id) async {
    final db = await _database;
    final result = await db.query('repairs', where: 'id = ?', whereArgs: [id]);

    if (result.isEmpty) return null;

    return RepairModel.fromJson(result.first);
  }

  /// UPDATE REPAIR
  Future<int> updateRepair(RepairModel repair) async {
    final db = await _database;
    final map = repair.toJson();

    map.remove('id');
    map.remove('userId'); // ensure no user separation

    return await db.update(
      'repairs',
      map,
      where: 'id = ?',
      whereArgs: [repair.id],
    );
  }

  /// DELETE REPAIR
  Future<int> deleteRepair(int id) async {
    await SyncRepository.recordTombstoneById('repairs', id);
    final db = await _database;
    return await db.delete('repairs', where: 'id = ?', whereArgs: [id]);
  }

  /// SEARCH REPAIRS (GLOBAL)
  Future<List<RepairModel>> searchRepairs(String keyword) async {
    final db = await _database;
    final result = await db.query(
      'repairs',
      where: 'itemDescription LIKE ?',
      whereArgs: ['%$keyword%'],
    );

    return result.map((e) => RepairModel.fromJson(e)).toList();
  }

  /// UNSYNCED REPAIRS (GLOBAL)
  Future<List<RepairModel>> getUnsyncedRepairs() async {
    final db = await _database;
    final result = await db.query(
      'repairs',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => RepairModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    final db = await _database;
    await db.update(
      'repairs',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _database;
    await db.update(
      'repairs',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
