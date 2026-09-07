import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../models/jewellery_item_model.dart';
import '../models/gold_rate_model.dart';
import '../providers/category_provider.dart';
import '../providers/sale_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/inventory_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/gold_rate_provider.dart';
import '../providers/repair_provider.dart';
import '../providers/old_gold_provider.dart';
import '../providers/exchange_provider.dart';
import '../providers/custom_order_provider.dart';

class DashboardProvider extends ChangeNotifier {
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// ================= TODAY STATS =================

  double todaySalesAmount = 0;
  int todaySalesCount = 0;
  double todayPayments = 0;
  double todayExpenses = 0;
  double todayProfit = 0;

  /// ================= INVENTORY =================

  int totalInventoryItems = 0;
  double totalGoldWeight = 0;
  int lowStockItems = 0;

  /// ================= FINANCIAL =================

  double monthlyRevenue = 0;
  double monthlyExpenses = 0;
  double monthlyProfit = 0;

  /// ================= TABLE DATA =================

  List<dynamic> lowStockProducts = [];
  List<dynamic> latestSales = [];

  /// ================= GOLD RATES =================

  double goldRate24k = 0;
  double goldRate22k = 0;
  double goldRate21k = 0;
  double silverRate = 0;

  /// The rate row the figures above came from (today's if entered,
  /// otherwise the most recent one).
  GoldRateModel? currentRate;

  /// Last rate recorded before today, for the dashboard's comparison.
  GoldRateModel? previousRate;

  /// Date [previousRate] was recorded on.
  DateTime? previousRateDate;

  /// True once today's rate has been entered.
  bool hasTodayRate = false;

  /// ================= CATEGORY BREAKDOWN =================

  /// Per-category stock summary powering the dashboard cards.
  List<CategoryStat> categoryStats = [];

  /// Retail value of everything in stock.
  double totalStockValue = 0;

  /// ================= PENDING WORK =================

  int pendingRepairs = 0;
  int pendingCustomOrders = 0;

  /// ================= CUSTOMER INSIGHTS =================

  int totalCustomers = 0;
  int customersWithBalance = 0;
  double totalPendingBalance = 0;

  /// ================= OLD GOLD =================

  int oldGoldTransactionsToday = 0;
  double oldGoldWeightToday = 0;

  /// ================= EXCHANGES =================

  int exchangesToday = 0;

  /// ================= TOP SELLING =================

  List<dynamic> topSellingItems = [];

  /// ================= CUSTOMER NAMES MAP =================
  Map<int, String> customerNames = {};

  // ✅ Safe date parse helper — null ya invalid date pe crash nahi hoga
  DateTime? _tryParse(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return null;
    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }

  /// ================= LOAD DASHBOARD =================

  Future<void> loadDashboard(BuildContext context) async {
    _isLoading = true;
    notifyListeners();

    final saleProvider = context.read<SaleProvider>();
    final customerProvider = context.read<CustomerProvider>();
    final inventoryProvider = context.read<InventoryProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final goldRateProvider = context.read<GoldRateProvider>();
    final repairProvider = context.read<RepairProvider>();
    final oldGoldProvider = context.read<OldGoldProvider>();
    final exchangeProvider = context.read<ExchangeProvider>();
    final customOrderProvider = context.read<CustomOrderProvider>();
    final categoryProvider = context.read<CategoryProvider>();

    /// Pehle sab providers ka data load karo
    await Future.wait([
      saleProvider.loadSales(),
      saleProvider.loadPayments(),
      customerProvider.loadCustomers(),
      inventoryProvider.loadItems(),
      expenseProvider.loadExpenses(),
      goldRateProvider.loadRates(),
      repairProvider.loadRepairs(),
      oldGoldProvider.loadPurchases(),
      exchangeProvider.loadExchanges(),
      customOrderProvider.loadOrders(),
      categoryProvider.loadCategories(),
    ]);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final startMonth = DateTime(now.year, now.month, 1);

    /// ================= SALES =================

    todaySalesAmount = 0;
    todaySalesCount = 0;
    todayPayments = 0;

    for (var sale in saleProvider.sales) {
      // ✅ null check — createdOn null hai toh skip karo
      final date = _tryParse(sale.createdOn);
      if (date == null) continue;
      if (!date.isBefore(today) && date.isBefore(tomorrow)) {
        todaySalesAmount += sale.totalAmount ?? 0;
        todaySalesCount++;
      }
    }

    for (var payment in saleProvider.allPayments) {
      // ✅ null check — paymentDate null hai toh skip karo
      final date = _tryParse(payment.paymentDate);
      if (date == null) continue;
      if (!date.isBefore(today) && date.isBefore(tomorrow)) {
        todayPayments += payment.amount ?? 0;
      }
    }

    /// ================= EXPENSES =================

    todayExpenses = 0;

    for (var e in expenseProvider.expenses) {
      // ✅ null check
      final date = _tryParse(e.createdOn);
      if (date == null) continue;
      if (!date.isBefore(today) && date.isBefore(tomorrow)) {
        todayExpenses += e.amount ?? 0;
      }
    }

    todayProfit = todaySalesAmount - todayExpenses;

    /// ================= INVENTORY =================

    totalInventoryItems = inventoryProvider.items.length;
    totalGoldWeight = 0;
    lowStockItems = 0;

    for (var item in inventoryProvider.items) {
      totalGoldWeight += item.netWeight ?? 0;
      if ((item.quantity ?? 0) < 3) lowStockItems++;
    }

    lowStockProducts = inventoryProvider.items
        .where((item) => (item.quantity ?? 0) < 3)
        .take(5)
        .toList();

    /// ================= GOLD RATES =================
    ///
    /// Read through the provider's resolution helpers rather than picking
    /// a row out of the list: this used to take `rates.last` (the *oldest*
    /// row, since the list is newest-first) while the POS took the newest,
    /// so the dashboard and the till could quote different rates.

    currentRate = goldRateProvider.effectiveRate;
    previousRate = goldRateProvider.yesterdayRate;
    previousRateDate = goldRateProvider.yesterdayRateDate;
    hasTodayRate = goldRateProvider.hasTodayRate;

    goldRate24k = currentRate?.rate24k ?? 0;
    goldRate22k = currentRate?.rate22k ?? 0;
    goldRate21k = currentRate?.rate21k ?? 0;
    silverRate = currentRate?.silverRate ?? 0;

    /// ================= CATEGORY BREAKDOWN =================

    categoryStats = _buildCategoryStats(
      categoryProvider.categories,
      inventoryProvider.items,
    );
    totalStockValue = categoryStats.fold<double>(
      0,
      (acc, c) => acc + c.stockValue,
    );

    /// ================= CUSTOMER INSIGHTS =================

    totalCustomers = customerProvider.customers.length;
    customersWithBalance = 0;
    totalPendingBalance = 0;

    customerNames = {};
    for (var customer in customerProvider.customers) {
      if (customer.id != null) {
        customerNames[customer.id!] = customer.name ?? "Unknown";
      }
    }

    for (var c in customerProvider.customers) {
      if ((c.creditBalance ?? 0) > 0) {
        customersWithBalance++;
        totalPendingBalance += c.creditBalance ?? 0;
      }
    }

    /// ================= OLD GOLD =================

    oldGoldTransactionsToday = 0;
    oldGoldWeightToday = 0;

    for (var p in oldGoldProvider.purchases) {
      // ✅ null check
      final date = _tryParse(p.createdOn);
      if (date == null) continue;
      if (!date.isBefore(today) && date.isBefore(tomorrow)) {
        oldGoldTransactionsToday++;
        oldGoldWeightToday += p.netWeight ?? 0;
      }
    }

    /// ================= EXCHANGES =================

    exchangesToday = 0;

    for (var e in exchangeProvider.exchanges) {
      // ✅ null check
      final date = _tryParse(e.createdOn);
      if (date == null) continue;
      if (!date.isBefore(today) && date.isBefore(tomorrow)) {
        exchangesToday++;
      }
    }

    /// ================= PENDING WORK =================

    pendingRepairs = repairProvider.repairs
        .where((r) => r.status != "done")
        .length;

    pendingCustomOrders = customOrderProvider.orders
        .where((o) => o.status != "completed")
        .length;

    /// ================= MONTHLY FINANCIAL =================

    monthlyRevenue = 0;
    monthlyExpenses = 0;

    for (var sale in saleProvider.sales) {
      // ✅ null check
      final date = _tryParse(sale.createdOn);
      if (date == null) continue;
      if (!date.isBefore(startMonth)) {
        monthlyRevenue += sale.totalAmount ?? 0;
      }
    }

    for (var e in expenseProvider.expenses) {
      // ✅ null check
      final date = _tryParse(e.createdOn);
      if (date == null) continue;
      if (!date.isBefore(startMonth)) {
        monthlyExpenses += e.amount ?? 0;
      }
    }

    monthlyProfit = monthlyRevenue - monthlyExpenses;

    /// ================= LATEST SALES =================

    latestSales = saleProvider.sales.take(5).toList();

    /// ================= TOP SELLING =================

    topSellingItems = saleProvider.sales.take(5).toList();

    _isLoading = false;
    notifyListeners();
  }

  /// Groups inventory by category. Items whose category was deleted (or
  /// never set) are collected under "Uncategorised" rather than dropped,
  /// so the card totals always reconcile with the inventory screen.
  List<CategoryStat> _buildCategoryStats(
    List<CategoryModel> categories,
    List<JewelleryItemModel> items,
  ) {
    final byId = <int?, CategoryStat>{};

    for (final c in categories) {
      byId[c.id] = CategoryStat(id: c.id, name: c.name);
    }

    for (final item in items) {
      final key = byId.containsKey(item.categoryId) ? item.categoryId : null;
      final stat = byId.putIfAbsent(
        key,
        () => CategoryStat(id: null, name: 'Uncategorised'),
      );

      final qty = item.quantity;
      stat.productCount += 1;
      stat.totalQuantity += qty;
      stat.totalWeight += item.netWeight * qty;
      stat.stockValue += item.salePrice * qty;
      if (qty < 3) stat.lowStockCount += 1;
    }

    final out = byId.values.where((c) => c.productCount > 0).toList()
      ..sort((a, b) => b.stockValue.compareTo(a.stockValue));
    return out;
  }
}

/// Stock summary for one category, shown as a dashboard card.
class CategoryStat {
  CategoryStat({required this.id, required this.name});

  /// `null` for the synthetic "Uncategorised" bucket.
  final int? id;
  final String name;

  /// Distinct products filed under the category.
  int productCount = 0;

  /// Sum of on-hand quantities across those products.
  int totalQuantity = 0;

  /// Net metal weight on hand, in grams.
  double totalWeight = 0;

  /// Retail value on hand (sale price x quantity).
  double stockValue = 0;

  /// Products with fewer than three pieces left.
  int lowStockCount = 0;
}
