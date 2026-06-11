import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/models/report_models.dart';

class LocalReportService {
  final DatabaseService _dbService = DatabaseService();

  Future<Database> get _db async => await _dbService.database;

  /// ---------------- SALES SUMMARY ----------------
  Future<List<SalesSummaryReport>> salesSummary({
    required DateTime start,
    required DateTime end,
    required int userId,
    int? customerId,
    String? paymentStatus,
  }) async {
    final db = await _db;

    // COALESCE ensures that if createdOn is NULL, it falls back to current time
    String where =
        "DATE(COALESCE(s.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND s.userId = ?";
    List args = [start.toIso8601String(), end.toIso8601String(), userId];

    if (customerId != null) {
      where += " AND s.customerId=?";
      args.add(customerId);
    }

    if (paymentStatus != null) {
      where += " AND s.paymentStatus=?";
      args.add(paymentStatus);
    }

    final result = await db.rawQuery('''
      SELECT 
      s.invoiceNumber,
      c.name as customer,
      s.totalAmount,
      s.discount,
      s.finalAmount,
      s.paymentStatus,
      s.paymentMethod,
      COALESCE(s.createdOn, CURRENT_TIMESTAMP) as createdOn
      FROM sales s
      LEFT JOIN customers c ON c.id = s.customerId
      WHERE $where
      ORDER BY COALESCE(s.createdOn, CURRENT_TIMESTAMP) DESC
    ''', args);

    return result.map((e) => SalesSummaryReport.fromMap(e)).toList();
  }

  /// ---------------- SALES ITEMS ----------------
  Future<List<SalesItemReport>> salesItems({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT 
      j.name as itemName,
      cat.name as category,
      si.weight,
      si.makingCharge,
      si.stonePrice,
      si.price,
      si.quantity,
      s.invoiceNumber,
      COALESCE(s.createdOn, CURRENT_TIMESTAMP) as createdOn
      FROM sale_items si
      LEFT JOIN jewellery_items j ON j.id = si.itemId
      LEFT JOIN categories cat ON cat.id = j.categoryId
      LEFT JOIN sales s ON s.id = si.saleId
      WHERE DATE(COALESCE(s.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND s.userId = ?
      ORDER BY COALESCE(s.createdOn, CURRENT_TIMESTAMP) DESC
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    return result.map((e) => SalesItemReport.fromMap(e)).toList();
  }

  /// ---------------- PAYMENT REPORT ----------------
  Future<List<PaymentReport>> payments({
    required DateTime start,
    required DateTime end,
    required int userId,
    String? method,
  }) async {
    final db = await _db;

    String where =
        "DATE(COALESCE(p.paymentDate, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND s.userId = ?";
    List args = [start.toIso8601String(), end.toIso8601String(), userId];

    if (method != null) {
      where += " AND p.method=?";
      args.add(method);
    }

    final result = await db.rawQuery('''
      SELECT
      s.invoiceNumber,
      c.name as customer,
      p.method,
      p.amount,
      COALESCE(p.paymentDate, CURRENT_TIMESTAMP) as paymentDate
      FROM payments p
      LEFT JOIN sales s ON s.id = p.saleId
      LEFT JOIN customers c ON c.id = s.customerId
      WHERE $where
      ORDER BY COALESCE(p.paymentDate, CURRENT_TIMESTAMP) DESC
    ''', args);

    return result.map((e) => PaymentReport.fromMap(e)).toList();
  }

  /// ---------------- OLD GOLD PURCHASE ----------------
  Future<List<OldGoldReport>> oldGold({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      c.name as customer,
      og.grossWeight,
      og.stoneWeight,
      og.netWeight,
      og.finalWeight,
      og.rateUsed,
      og.totalPaid,
      COALESCE(og.createdOn, CURRENT_TIMESTAMP) as createdOn
      FROM old_gold_purchases og
      LEFT JOIN customers c ON c.id = og.customerId
      WHERE DATE(COALESCE(og.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND og.userId = ?
      ORDER BY COALESCE(og.createdOn, CURRENT_TIMESTAMP) DESC
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    return result.map((e) => OldGoldReport.fromMap(e)).toList();
  }

  /// ---------------- GOLD EXCHANGE ----------------
  Future<List<ExchangeReport>> exchanges({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      c.name as customer,
      e.oldGoldWeight,
      e.oldGoldRate,
      e.oldGoldValue,
      e.newItemPrice,
      e.balanceAmount,
      COALESCE(e.createdOn, CURRENT_TIMESTAMP) as createdOn
      FROM exchanges e
      LEFT JOIN customers c ON c.id = e.customerId
      WHERE DATE(COALESCE(e.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND e.userId = ?
      ORDER BY COALESCE(e.createdOn, CURRENT_TIMESTAMP) DESC
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    return result.map((e) => ExchangeReport.fromMap(e)).toList();
  }

  /// ---------------- GOLD MOVEMENT ----------------
  Future<GoldMovementReport> goldMovement({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final sold = await db.rawQuery(
      '''
      SELECT SUM(si.weight) as total
      FROM sale_items si
      LEFT JOIN sales s ON s.id = si.saleId
      WHERE DATE(COALESCE(s.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND s.userId = ?
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    final purchased = await db.rawQuery(
      '''
      SELECT SUM(og.finalWeight) as total
      FROM old_gold_purchases og
      WHERE DATE(COALESCE(og.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND og.userId = ?
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    final exchanged = await db.rawQuery(
      '''
      SELECT SUM(e.oldGoldWeight) as total
      FROM exchanges e
      WHERE DATE(COALESCE(e.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND e.userId = ?
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    return GoldMovementReport(
      sold: ((sold.first["total"] ?? 0) as num).toDouble(),
      purchased: ((purchased.first["total"] ?? 0) as num).toDouble(),
      exchanged: ((exchanged.first["total"] ?? 0) as num).toDouble(),
    );
  }

  /// ---------------- INVENTORY STOCK ----------------
  Future<List<InventoryStockReport>> inventoryStock({
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      j.name,
      c.name as category,
      j.purity,
      j.grossWeight,
      j.netWeight,
      j.quantity,
      j.purchasePrice,
      (j.purchasePrice * j.quantity) as stockValue
      FROM jewellery_items j
      LEFT JOIN categories c ON c.id = j.categoryId
      WHERE j.userId = ?
    ''',
      [userId],
    );

    return result.map((e) => InventoryStockReport.fromMap(e)).toList();
  }

  /// ---------------- INVENTORY MOVEMENT ----------------
  Future<List<InventoryMovementReport>> inventoryMovement({
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      j.name as item,
      l.action,
      l.quantity,
      l.weight,
      l.referenceId,
      COALESCE(l.createdOn, CURRENT_TIMESTAMP) as createdOn
      FROM inventory_logs l
      LEFT JOIN jewellery_items j ON j.id = l.itemId
      WHERE l.userId = ?
      ORDER BY COALESCE(l.createdOn, CURRENT_TIMESTAMP) DESC
    ''',
      [userId],
    );

    return result.map((e) => InventoryMovementReport.fromMap(e)).toList();
  }

  /// ---------------- EXPENSE REPORT ----------------
  Future<List<ExpenseReport>> expenses({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      e.title,
      e.category,
      e.amount,
      COALESCE(e.expenseDate, CURRENT_TIMESTAMP) as expenseDate
      FROM expenses e
      WHERE DATE(COALESCE(e.expenseDate, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND e.userId = ?
      ORDER BY COALESCE(e.expenseDate, CURRENT_TIMESTAMP) DESC
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    return result.map((e) => ExpenseReport.fromMap(e)).toList();
  }

  /// ---------------- PROFIT REPORT ----------------
  Future<ProfitReport> profit({
    required DateTime start,
    required DateTime end,
    required int userId,
  }) async {
    final db = await _db;

    final revenue = await db.rawQuery(
      '''
      SELECT SUM(s.finalAmount) as total
      FROM sales s
      WHERE DATE(COALESCE(s.createdOn, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND s.userId = ?
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    final exp = await db.rawQuery(
      '''
      SELECT SUM(e.amount) as total
      FROM expenses e
      WHERE DATE(COALESCE(e.expenseDate, CURRENT_TIMESTAMP)) BETWEEN DATE(?) AND DATE(?) AND e.userId = ?
    ''',
      [start.toIso8601String(), end.toIso8601String(), userId],
    );

    double rev = ((revenue.first["total"] ?? 0) as num).toDouble();
    double expensesTotal = ((exp.first["total"] ?? 0) as num).toDouble();

    return ProfitReport(
      revenue: rev,
      expenses: expensesTotal,
      profit: rev - expensesTotal,
    );
  }

  /// ---------------- CUSTOMER PURCHASE ----------------
  Future<List<CustomerPurchaseReport>> customerPurchases({
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      c.name,
      COUNT(s.id) as totalPurchases,
      SUM(s.finalAmount) as totalAmount,
      MAX(COALESCE(s.createdOn, CURRENT_TIMESTAMP)) as lastPurchase
      FROM customers c
      LEFT JOIN sales s ON s.customerId = c.id
      WHERE c.userId = ?
      GROUP BY c.id
    ''',
      [userId],
    );

    return result.map((e) => CustomerPurchaseReport.fromMap(e)).toList();
  }

  /// ---------------- CUSTOMER BALANCE ----------------
  Future<List<CustomerBalanceReport>> customerBalances({
    required int userId,
  }) async {
    final db = await _db;

    final result = await db.rawQuery(
      '''
      SELECT
      c.name,
      SUM(s.finalAmount) as totalSales,
      SUM(p.amount) as totalPaid,
      (SUM(s.finalAmount) - SUM(p.amount)) as remainingBalance
      FROM customers c
      LEFT JOIN sales s ON s.customerId = c.id
      LEFT JOIN payments p ON p.saleId = s.id
      WHERE c.userId = ?
      GROUP BY c.id
    ''',
      [userId],
    );

    return result.map((e) => CustomerBalanceReport.fromMap(e)).toList();
  }
}
