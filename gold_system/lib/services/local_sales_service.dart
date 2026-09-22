// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/sale_model.dart';
// import 'package:assan_jewel/models/sale_item_model.dart';
// import 'package:assan_jewel/models/payment_model.dart';

// class LocalSalesService {
//   static final LocalSalesService _instance = LocalSalesService._internal();

//   factory LocalSalesService() => _instance;

//   LocalSalesService._internal();

//   final _dbService = DatabaseService();

//   /// ==============================
//   /// CREATE SALE WITH ITEMS + PAYMENTS
//   /// ==============================
//   Future<int> createSale({
//     required SaleModel sale,
//     required List<SaleItemModel> items,
//     required List<PaymentModel> payments,
//   }) async {
//     final db = await _dbService.database;

//     return await db.transaction((txn) async {
//       /// INSERT SALE
//       final saleMap = sale.toJson();
//       saleMap.remove('id');

//       final saleId = await txn.insert(
//         'sales',
//         saleMap,
//         conflictAlgorithm: ConflictAlgorithm.replace,
//       );

//       /// INSERT SALE ITEMS
//       for (var item in items) {
//         final map = item.toJson();

//         map.remove('id');
//         map['saleId'] = saleId;

//         await txn.insert(
//           'sale_items',
//           map,
//           conflictAlgorithm: ConflictAlgorithm.replace,
//         );
//       }

//       /// INSERT PAYMENTS
//       for (var payment in payments) {
//         final map = payment.toJson();

//         map.remove('id');
//         map['saleId'] = saleId;

//         await txn.insert(
//           'payments',
//           map,
//           conflictAlgorithm: ConflictAlgorithm.replace,
//         );
//       }

//       return saleId;
//     });
//   }

//   /// ==============================
//   /// GET ALL SALES
//   /// ==============================
//   Future<List<SaleModel>> getSales(int userId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'sales',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => SaleModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// GET SALE BY ID
//   /// ==============================
//   Future<SaleModel?> getSaleById(int id, int userId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'sales',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return SaleModel.fromJson(result.first);
//   }

//   /// ==============================
//   /// GET SALE ITEMS
//   /// ==============================
//   Future<List<SaleItemModel>> getSaleItems(int saleId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'sale_items',
//       where: 'saleId = ?',
//       whereArgs: [saleId],
//     );

//     return result.map((e) => SaleItemModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// GET PAYMENTS
//   /// ==============================
//   Future<List<PaymentModel>> getPayments(int saleId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'payments',
//       where: 'saleId = ?',
//       whereArgs: [saleId],
//     );

//     return result.map((e) => PaymentModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// DELETE SALE
//   /// ==============================
//   Future<void> deleteSale(int id) async {
//     final db = await _dbService.database;

//     await db.transaction((txn) async {
//       await txn.delete('sale_items', where: 'saleId = ?', whereArgs: [id]);

//       await txn.delete('payments', where: 'saleId = ?', whereArgs: [id]);

//       await txn.delete('sales', where: 'id = ?', whereArgs: [id]);
//     });
//   }

//   /// ==============================
//   /// SEARCH SALES (Invoice / Customer)
//   /// ==============================
//   Future<List<SaleModel>> searchSales(String keyword, int userId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'sales',
//       where: 'invoiceNumber LIKE ? AND userId = ?',
//       whereArgs: ['%$keyword%', userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => SaleModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// UNSYNCED SALES
//   /// ==============================
//   Future<List<SaleModel>> getUnsyncedSales(int userId) async {
//     final db = await _dbService.database;

//     final result = await db.query(
//       'sales',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => SaleModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// UPDATE SERVER ID
//   /// ==============================
//   Future<void> updateServerId(int id, int serverId) async {
//     final db = await _dbService.database;

//     await db.update(
//       'sales',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ==============================
//   /// UPDATE SYNC STATUS
//   /// ==============================
//   Future<void> updateSyncStatus(int id, int status) async {
//     final db = await _dbService.database;

//     await db.update(
//       'sales',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// ==============================
//   /// MARK SALE ITEMS SYNCED
//   /// ==============================
//   Future<void> markSaleItemsSynced(int saleId) async {
//     final db = await _dbService.database;

//     await db.update(
//       'sale_items',
//       {'isSynced': 1},
//       where: 'saleId = ?',
//       whereArgs: [saleId],
//     );
//   }

//   /// ==============================
//   /// MARK PAYMENTS SYNCED
//   /// ==============================
//   Future<void> markPaymentsSynced(int saleId) async {
//     final db = await _dbService.database;

//     await db.update(
//       'payments',
//       {'isSynced': 1},
//       where: 'saleId = ?',
//       whereArgs: [saleId],
//     );
//   }

//   /// ==============================
//   /// GET ALL PAYMENTS
//   /// ==============================
//   Future<List<PaymentModel>> getAllPayments(int userId) async {
//     final db = await _dbService.database;

//     final result = await db.rawQuery('''
//       SELECT p.* FROM payments p
//       LEFT JOIN sales s ON s.id = p.saleId
//       WHERE s.userId = ?
//       ORDER BY p.id DESC
//     ''', [userId]);

//     return result.map((e) => PaymentModel.fromJson(e)).toList();
//   }

//   /// ==============================
//   /// DELETE PAYMENT
//   /// ==============================
//   Future<void> deletePayment(int id) async {
//     final db = await _dbService.database;

//     await db.delete('payments', where: 'id = ?', whereArgs: [id]);
//   }
// }



import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/sale_model.dart';
import 'package:assan_jewel/models/sale_item_model.dart';
import 'package:assan_jewel/models/payment_model.dart';

class LocalSalesService {
  static final LocalSalesService _instance = LocalSalesService._internal();

  factory LocalSalesService() => _instance;

  LocalSalesService._internal();

  final _dbService = DatabaseService();

  /// ==============================
  /// CREATE SALE WITH ITEMS + PAYMENTS
  /// ==============================
  Future<int> createSale({
    required SaleModel sale,
    required List<SaleItemModel> items,
    required List<PaymentModel> payments,
  }) async {
    final db = await _dbService.database;

    // Every row gets a timestamp, from one clock, here. Callers used to be
    // trusted to set `createdOn` and none of them did, so sales landed with
    // a NULL date: the dashboard's "today" and "this month" figures skip
    // undated rows and therefore always read zero, receipts printed with no
    // date, and any date-ordered report silently dropped the sale.
    final now = DateTime.now().toIso8601String();

    return await db.transaction((txn) async {
      final saleMap = sale.toJson();
      saleMap.remove('id');
      saleMap['createdOn'] ??= now;

      final saleId = await txn.insert(
        'sales',
        saleMap,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (var item in items) {
        final map = item.toJson();
        map.remove('id');
        map['saleId'] = saleId;
        map['createdOn'] ??= now;

        await txn.insert(
          'sale_items',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (var payment in payments) {
        // Don't persist a "Cash / 0" stub when the customer paid nothing —
        // that row shows up on the ledger as a fake "Payment received".
        if ((payment.amount ?? 0) <= 0) continue;
        final map = payment.toJson();
        map.remove('id');
        map['saleId'] = saleId;
        map['createdOn'] ??= now;
        map['paymentDate'] ??= now;

        await txn.insert(
          'payments',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      return saleId;
    });
  }

  /// ==============================
  /// GET ALL SALES
  /// ==============================
  Future<List<SaleModel>> getSales() async {
    final db = await _dbService.database;

    final result = await db.query(
      'sales',
      orderBy: 'id DESC',
    );

    return result.map((e) => SaleModel.fromJson(e)).toList();
  }

  /// ==============================
  /// GET SALE BY ID
  /// ==============================
  Future<SaleModel?> getSaleById(int id) async {
    final db = await _dbService.database;

    final result = await db.query(
      'sales',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return SaleModel.fromJson(result.first);
  }

  /// ==============================
  /// GET SALE ITEMS
  /// ==============================
  Future<List<SaleItemModel>> getSaleItems(int saleId) async {
    final db = await _dbService.database;

    final result = await db.query(
      'sale_items',
      where: 'saleId = ?',
      whereArgs: [saleId],
    );

    return result.map((e) => SaleItemModel.fromJson(e)).toList();
  }

  /// All sale lines (for overall COGS / reports).
  Future<List<SaleItemModel>> getAllSaleItems() async {
    final db = await _dbService.database;
    final result = await db.query('sale_items');
    return result.map((e) => SaleItemModel.fromJson(e)).toList();
  }

  /// ==============================
  /// GET PAYMENTS
  /// ==============================
  Future<List<PaymentModel>> getPayments(int saleId) async {
    final db = await _dbService.database;

    final result = await db.query(
      'payments',
      where: 'saleId = ?',
      whereArgs: [saleId],
    );

    return result.map((e) => PaymentModel.fromJson(e)).toList();
  }

  /// ==============================
  /// DELETE SALE
  /// ==============================
  Future<void> deleteSale(int id) async {
    await SyncRepository.recordTombstoneById('sales', id);
    final db = await _dbService.database;

    await db.transaction((txn) async {
      await txn.delete('sale_items', where: 'saleId = ?', whereArgs: [id]);
      await txn.delete('payments', where: 'saleId = ?', whereArgs: [id]);
      await txn.delete('sales', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// ==============================
  /// SEARCH SALES
  /// ==============================
  Future<List<SaleModel>> searchSales(String keyword) async {
    final db = await _dbService.database;

    final result = await db.query(
      'sales',
      where: 'invoiceNumber LIKE ?',
      whereArgs: ['%$keyword%'],
      orderBy: 'id DESC',
    );

    return result.map((e) => SaleModel.fromJson(e)).toList();
  }

  /// ==============================
  /// UNSYNCED SALES
  /// ==============================
  Future<List<SaleModel>> getUnsyncedSales() async {
    final db = await _dbService.database;

    final result = await db.query(
      'sales',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => SaleModel.fromJson(e)).toList();
  }

  /// ==============================
  /// UPDATE SERVER ID
  /// ==============================
  Future<void> updateServerId(int id, int serverId) async {
    final db = await _dbService.database;

    await db.update(
      'sales',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ==============================
  /// UPDATE SYNC STATUS
  /// ==============================
  Future<void> updateSyncStatus(int id, int status) async {
    final db = await _dbService.database;

    await db.update(
      'sales',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// ==============================
  /// MARK SALE ITEMS SYNCED
  /// ==============================
  Future<void> markSaleItemsSynced(int saleId) async {
    final db = await _dbService.database;

    await db.update(
      'sale_items',
      {'isSynced': 1},
      where: 'saleId = ?',
      whereArgs: [saleId],
    );
  }

  /// ==============================
  /// MARK PAYMENTS SYNCED
  /// ==============================
  Future<void> markPaymentsSynced(int saleId) async {
    final db = await _dbService.database;

    await db.update(
      'payments',
      {'isSynced': 1},
      where: 'saleId = ?',
      whereArgs: [saleId],
    );
  }

  /// ==============================
  /// GET ALL PAYMENTS
  /// ==============================
  Future<List<PaymentModel>> getAllPayments() async {
    final db = await _dbService.database;

    final result = await db.rawQuery('''
      SELECT p.* FROM payments p
      LEFT JOIN sales s ON s.id = p.saleId
      ORDER BY p.id DESC
    ''');

    return result.map((e) => PaymentModel.fromJson(e)).toList();
  }

  /// ==============================
  /// DELETE PAYMENT
  /// ==============================
  Future<void> deletePayment(int id) async {
    final db = await _dbService.database;

    await db.delete('payments', where: 'id = ?', whereArgs: [id]);
  }
}