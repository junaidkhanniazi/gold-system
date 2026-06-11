// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/expense_model.dart';

// class LocalExpenseService {
//   final DatabaseService _dbService = DatabaseService();

//   Future<Database> get _db async => await _dbService.database;

//   /// INIT
//   Future<void> init() async {
//     await _db;
//   }

//   /// GET ALL
//   Future<List<ExpenseModel>> getExpenses(int userId) async {
//     final db = await _db;

//     final result = await db.query(
//       "expenses",
//       where: "userId = ?",
//       whereArgs: [userId],
//       orderBy: "expenseDate DESC",
//     );

//     return result.map((e) => ExpenseModel.fromJson(e)).toList();
//   }

//   /// GET BY ID
//   Future<ExpenseModel?> getExpenseById(int id, int userId) async {
//     final db = await _db;

//     final result = await db.query(
//       "expenses",
//       where: "id = ? AND userId = ?",
//       whereArgs: [id, userId],
//     );

//     if (result.isNotEmpty) {
//       return ExpenseModel.fromJson(result.first);
//     }

//     return null;
//   }

//   /// CREATE
//   Future<int> addExpense(ExpenseModel expense) async {
//     final db = await _db;

//     return await db.insert(
//       "expenses",
//       expense.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// UPDATE
//   Future<int> updateExpense(ExpenseModel expense) async {
//     final db = await _db;

//     return await db.update(
//       "expenses",
//       expense.toJson(),
//       where: "id = ?",
//       whereArgs: [expense.id],
//     );
//   }

//   /// DELETE
//   Future<int> deleteExpense(int id) async {
//     final db = await _db;

//     return await db.delete("expenses", where: "id = ?", whereArgs: [id]);
//   }

//   /// UNSYNCED
//   Future<List<ExpenseModel>> getUnsyncedExpenses(int userId) async {
//     final db = await _db;

//     final result = await db.query(
//       "expenses",
//       where: "isSynced = ? AND userId = ?",
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => ExpenseModel.fromJson(e)).toList();
//   }

//   /// UPDATE SERVER ID
//   Future<void> updateServerId(int id, int serverId) async {
//     final db = await _db;

//     await db.update(
//       "expenses",
//       {"serverId": serverId},
//       where: "id = ?",
//       whereArgs: [id],
//     );
//   }

//   /// UPDATE SYNC STATUS
//   Future<void> updateSyncStatus(int id, int status) async {
//     final db = await _db;

//     await db.update(
//       "expenses",
//       {"isSynced": status},
//       where: "id = ?",
//       whereArgs: [id],
//     );
//   }
// }


import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/expense_model.dart';

class LocalExpenseService {
  final DatabaseService _dbService = DatabaseService();

  Future<Database> get _db async => await _dbService.database;

  /// INIT
  Future<void> init() async {
    await _db;
  }

  /// GET ALL (GLOBAL)
  Future<List<ExpenseModel>> getExpenses() async {
    final db = await _db;

    final result = await db.query(
      "expenses",
      orderBy: "expenseDate DESC",
    );

    return result.map((e) => ExpenseModel.fromJson(e)).toList();
  }

  /// GET BY ID
  Future<ExpenseModel?> getExpenseById(int id) async {
    final db = await _db;

    final result = await db.query(
      "expenses",
      where: "id = ?",
      whereArgs: [id],
    );

    if (result.isNotEmpty) {
      return ExpenseModel.fromJson(result.first);
    }

    return null;
  }

  /// CREATE
  Future<int> addExpense(ExpenseModel expense) async {
    final db = await _db;

    final data = expense.toJson();
    data.remove('userId'); // remove user separation
    data['isSynced'] = 0;

    return await db.insert(
      "expenses",
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// UPDATE
  Future<int> updateExpense(ExpenseModel expense) async {
    final db = await _db;

    final data = expense.toJson();
    data.remove('userId');
    data['isSynced'] = 0;

    return await db.update(
      "expenses",
      data,
      where: "id = ?",
      whereArgs: [expense.id],
    );
  }

  /// DELETE
  Future<int> deleteExpense(int id) async {
    await SyncRepository.recordTombstoneById('expenses', id);
    final db = await _db;

    return await db.delete(
      "expenses",
      where: "id = ?",
      whereArgs: [id],
    );
  }

  /// UNSYNCED (GLOBAL)
  Future<List<ExpenseModel>> getUnsyncedExpenses() async {
    final db = await _db;

    final result = await db.query(
      "expenses",
      where: "isSynced = ? OR isSynced IS NULL",
      whereArgs: [0],
    );

    return result.map((e) => ExpenseModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    final db = await _db;

    await db.update(
      "expenses",
      {"serverId": serverId},
      where: "id = ?",
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _db;

    await db.update(
      "expenses",
      {"isSynced": status},
      where: "id = ?",
      whereArgs: [id],
    );
  }
}
