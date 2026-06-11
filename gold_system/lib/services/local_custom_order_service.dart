import 'package:assan_jewel/models/custom_order.dart';
import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';

class LocalCustomOrderService {
  static final LocalCustomOrderService _instance =
      LocalCustomOrderService._internal();

  factory LocalCustomOrderService() => _instance;

  LocalCustomOrderService._internal();

  // ✅ FIX: Database? instead of late Database
  // init() call ki zaroorat nahi — lazy getter auto-initialize karta hai
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    _db = await DatabaseService().database;
    return _db!;
  }

  /// CREATE ORDER
  Future<int> createOrder(CustomOrderModel order) async {
    final db = await _database;
    final data = order.toJson();

    // Remove userId if exists
    data.remove('userId');

    return await db.insert(
      'custom_orders',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL ORDERS (GLOBAL)
  Future<List<CustomOrderModel>> getOrders() async {
    final db = await _database;
    final result = await db.query('custom_orders', orderBy: 'id DESC');

    return result.map((e) => CustomOrderModel.fromJson(e)).toList();
  }

  /// GET ORDER BY ID
  Future<CustomOrderModel?> getOrderById(int id) async {
    final db = await _database;
    final result = await db.query(
      'custom_orders',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return CustomOrderModel.fromJson(result.first);
  }

  /// UPDATE ORDER
  Future<int> updateOrder(CustomOrderModel order) async {
    final db = await _database;
    final map = order.toJson();

    map.remove('id');
    map.remove('userId'); // ensure no user separation

    return await db.update(
      'custom_orders',
      map,
      where: 'id = ?',
      whereArgs: [order.id],
    );
  }

  /// DELETE ORDER
  Future<int> deleteOrder(int id) async {
    await SyncRepository.recordTombstoneById('custom_orders', id);
    final db = await _database;
    return await db.delete('custom_orders', where: 'id = ?', whereArgs: [id]);
  }

  /// SEARCH ORDERS (GLOBAL)
  Future<List<CustomOrderModel>> searchOrders(String keyword) async {
    final db = await _database;
    final result = await db.query(
      'custom_orders',
      where: 'designDetails LIKE ?',
      whereArgs: ['%$keyword%'],
    );

    return result.map((e) => CustomOrderModel.fromJson(e)).toList();
  }

  /// UNSYNCED ORDERS (GLOBAL)
  Future<List<CustomOrderModel>> getUnsyncedOrders() async {
    final db = await _database;
    final result = await db.query(
      'custom_orders',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => CustomOrderModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    final db = await _database;
    await db.update(
      'custom_orders',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _database;
    await db.update(
      'custom_orders',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
