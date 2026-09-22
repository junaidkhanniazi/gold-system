import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/core/uuid_util.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/models/customer_ledger_entry_model.dart';
import 'package:assan_jewel/sync/sync_repository.dart';

class LocalCustomerLedgerEntryService {
  final DatabaseService _dbService = DatabaseService();

  Future<Database> get _db async => await _dbService.database;

  Future<void> init() async {
    await _db;
  }

  Future<List<CustomerLedgerEntryModel>> getEntries({int? customerId}) async {
    final db = await _db;
    final result = await db.query(
      'customer_ledger_entries',
      where: customerId == null
          ? '(isDeleted = 0 OR isDeleted IS NULL)'
          : 'customerId = ? AND (isDeleted = 0 OR isDeleted IS NULL)',
      whereArgs: customerId == null ? null : [customerId],
      orderBy: 'entryDate ASC, id ASC',
    );
    return result.map(CustomerLedgerEntryModel.fromJson).toList();
  }

  Future<CustomerLedgerEntryModel?> getById(int id) async {
    final db = await _db;
    final result = await db.query(
      'customer_ledger_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (result.isEmpty) return null;
    return CustomerLedgerEntryModel.fromJson(result.first);
  }

  Future<int> addEntry(CustomerLedgerEntryModel entry) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final data = <String, dynamic>{
      'serverId': entry.serverId,
      'customerId': entry.customerId,
      'entryDate': entry.entryDate ?? now,
      'description': entry.description,
      'debit': entry.debit,
      'credit': entry.credit,
      'createdOn': entry.createdOn ?? now,
      'userId': entry.userId,
      'isSynced': 0,
      'uuid': entry.uuid ?? newUuid(),
      'updatedAt': now,
      'isDeleted': 0,
    };

    final id = await db.insert(
      'customer_ledger_entries',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await _adjustCustomerBalance(entry.customerId, entry.net);
    return id;
  }

  Future<int> deleteEntry(int id) async {
    final existing = await getById(id);
    if (existing == null) return 0;

    await SyncRepository.recordTombstoneById('customer_ledger_entries', id);
    final db = await _db;
    final deleted = await db.delete(
      'customer_ledger_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted > 0) {
      await _adjustCustomerBalance(existing.customerId, -existing.net);
    }
    return deleted;
  }

  Future<List<CustomerLedgerEntryModel>> getUnsynced() async {
    final db = await _db;
    final result = await db.query(
      'customer_ledger_entries',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );
    return result.map(CustomerLedgerEntryModel.fromJson).toList();
  }

  Future<void> updateServerId(int id, int serverId) async {
    final db = await _db;
    await db.update(
      'customer_ledger_entries',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _db;
    await db.update(
      'customer_ledger_entries',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Bumps customers.creditBalance so the Customer List stays aligned with
  /// prior-khata dues. Never exposed as a client-writable customer field.
  Future<void> _adjustCustomerBalance(int? customerId, double delta) async {
    if (customerId == null || delta.abs() < 0.005) return;
    final db = await _db;
    await db.rawUpdate(
      'UPDATE customers SET creditBalance = COALESCE(creditBalance, 0) + ?, isSynced = 0 WHERE id = ?',
      [delta, customerId],
    );
  }
}
