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

  /// Day the activity metrics are computed for. Inventory cost/weight
  /// always reflect live stock (no historical shelf snapshots).
  DateTime _selectedDate = _dateOnly(DateTime.now());
  DateTime get selectedDate => _selectedDate;

  bool get isViewingToday {
    final now = _dateOnly(DateTime.now());
    return _selectedDate == now;
  }

  /// ================= DAY STATS (selected date) =================

  double todaySalesAmount = 0;
  int todaySalesCount = 0;
  double todayPayments = 0;
  double todayExpenses = 0;
  double todayProfit = 0;

  /// ================= INVENTORY (live stock) =================

  int totalInventoryItems = 0;

  /// Jewellery shelves only.
  double jewelleryGoldWeight = 0;
  double jewelleryPurchaseValue = 0;

  /// Old-gold purchases on record (cost = totalPaid).
  double oldGoldWeightOnHand = 0;
  double oldGoldPurchaseValue = 0;

  /// Jewellery + old gold. Exchange excluded.
  double totalGoldWeight = 0;
  double totalPurchaseValue = 0;
  int lowStockItems = 0;

  /// ================= OVERALL FINANCIAL (all-time, not date-filtered) =================

  double overallRevenue = 0;
  double overallExpenses = 0;
  /// `(revenue − COGS) − expenses` where COGS = sold qty × item purchasePrice.
  double overallProfit = 0;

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

  static DateTime _dateOnly(DateTime d) {
    final local = d.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Parses a stored timestamp into a local calendar day (no time).
  /// Date-only strings like `2026-09-21` are treated as that calendar day
  /// (not UTC midnight, which shifts the day in some timezones).
  DateTime? _calendarDay(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return null;
    final trimmed = dateStr.trim();
    final dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (dateOnly != null) {
      return DateTime(
        int.parse(dateOnly.group(1)!),
        int.parse(dateOnly.group(2)!),
        int.parse(dateOnly.group(3)!),
      );
    }
    try {
      // Accept ISO and `DateTime.toString()` ("yyyy-MM-dd hh:mm:ss.mmm").
      final normalized = trimmed.contains('T') || trimmed.contains(' ')
          ? trimmed
          : trimmed;
      final parsed = DateTime.parse(normalized).toLocal();
      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (_) {
      return null;
    }
  }

  bool _isOnSelectedDay(String? dateStr) {
    final day = _calendarDay(dateStr);
    return day != null && day == _selectedDate;
  }

  /// Jump the dashboard activity metrics to [date] (clamped to today).
  Future<void> setSelectedDate(BuildContext context, DateTime date) async {
    final next = _dateOnly(date);
    final today = _dateOnly(DateTime.now());
    final clamped = next.isAfter(today) ? today : next;
    if (clamped == _selectedDate) return;
    _selectedDate = clamped;
    // Paint the new date immediately, then recompute day metrics.
    notifyListeners();
    await loadDashboard(context);
  }

  Future<void> selectToday(BuildContext context) async {
    await setSelectedDate(context, DateTime.now());
  }

  /// ================= LOAD DASHBOARD =================

  Future<void> loadDashboard(BuildContext context) async {
    _isLoading = true;
    notifyListeners();

    try {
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

      if (!context.mounted) return;

      // Keep selected day from drifting into the future across midnight.
      final today = _dateOnly(DateTime.now());
      if (_selectedDate.isAfter(today)) _selectedDate = today;

      /// ================= SALES =================

      todaySalesAmount = 0;
      todaySalesCount = 0;
      todayPayments = 0;

      for (var sale in saleProvider.sales) {
        if (_isOnSelectedDay(sale.createdOn)) {
          todaySalesAmount += sale.totalAmount ?? 0;
          todaySalesCount++;
        }
      }

      for (var payment in saleProvider.allPayments) {
        if (_isOnSelectedDay(payment.paymentDate ?? payment.createdOn)) {
          todayPayments += payment.amount ?? 0;
        }
      }

      /// ================= EXPENSES =================
      /// Business date is [expenseDate]; createdOn is only when the row was typed.

      todayExpenses = 0;

      for (var e in expenseProvider.expenses) {
        if (_isOnSelectedDay(e.expenseDate ?? e.createdOn)) {
          todayExpenses += e.amount ?? 0;
        }
      }

      todayProfit = todaySalesAmount - todayExpenses;

      /// ================= INVENTORY / STOCK ASSETS =================
      /// Live stock only when viewing today. Past dates have no shelf
      /// snapshot — show zeros so the dashboard never leaks today's stock.

      if (isViewingToday) {
        totalInventoryItems = inventoryProvider.items.length;
        jewelleryGoldWeight = inventoryProvider.totalNetWeightOnHand;
        jewelleryPurchaseValue = inventoryProvider.totalPurchaseValueOnHand;
        oldGoldWeightOnHand = oldGoldProvider.totalWeightOnHand;
        oldGoldPurchaseValue = oldGoldProvider.totalPaidOnHand;
        totalGoldWeight = jewelleryGoldWeight + oldGoldWeightOnHand;
        totalPurchaseValue = jewelleryPurchaseValue + oldGoldPurchaseValue;
        lowStockItems = 0;
        for (var item in inventoryProvider.items) {
          if (item.quantity < 3) lowStockItems++;
        }
        lowStockProducts = inventoryProvider.items
            .where((item) => item.quantity < 3)
            .take(5)
            .toList();
        categoryStats = _buildCategoryStats(
          categoryProvider.categories,
          inventoryProvider.items,
        );
        totalStockValue = categoryStats.fold<double>(
          0,
          (acc, c) => acc + c.stockValue,
        );
      } else {
        totalInventoryItems = 0;
        jewelleryGoldWeight = 0;
        jewelleryPurchaseValue = 0;
        oldGoldWeightOnHand = 0;
        oldGoldPurchaseValue = 0;
        totalGoldWeight = 0;
        totalPurchaseValue = 0;
        lowStockItems = 0;
        lowStockProducts = [];
        categoryStats = [];
        totalStockValue = 0;
      }

      /// ================= GOLD RATES (selected day) =================
      /// Exact day only — no fallback to "latest", so a quiet day shows 0.

      currentRate = goldRateProvider.rateOn(_selectedDate);
      previousRate = goldRateProvider.rateBefore(_selectedDate);
      final prevRaw = previousRate?.createdOn;
      previousRateDate = prevRaw == null
          ? null
          : () {
              try {
                final d = DateTime.parse(prevRaw).toLocal();
                return DateTime(d.year, d.month, d.day);
              } catch (_) {
                return null;
              }
            }();
      hasTodayRate = currentRate != null;

      goldRate24k = currentRate?.rate24k ?? 0;
      goldRate22k = currentRate?.rate22k ?? 0;
      goldRate21k = currentRate?.rate21k ?? 0;
      silverRate = currentRate?.silverRate ?? 0;

      /// ================= CUSTOMER INSIGHTS =================
      /// Customer ledger is not day-scoped; keep live totals always.

      totalCustomers = customerProvider.customers.length;
      customersWithBalance = 0;
      totalPendingBalance = 0;

      customerNames = {};
      for (var customer in customerProvider.customers) {
        if (customer.id != null) {
          customerNames[customer.id!] = customer.name;
        }
      }

      for (var c in customerProvider.customers) {
        if (c.creditBalance > 0) {
          customersWithBalance++;
          totalPendingBalance += c.creditBalance;
        }
      }

      /// ================= OLD GOLD =================

      oldGoldTransactionsToday = 0;
      oldGoldWeightToday = 0;

      for (var p in oldGoldProvider.purchases) {
        if (_isOnSelectedDay(p.createdOn)) {
          oldGoldTransactionsToday++;
          oldGoldWeightToday += p.finalWeight ?? p.netWeight ?? 0;
        }
      }

      /// ================= EXCHANGES =================

      exchangesToday = 0;

      for (var e in exchangeProvider.exchanges) {
        if (_isOnSelectedDay(e.createdOn)) {
          exchangesToday++;
        }
      }

      /// ================= PENDING WORK =================
      /// Open repairs/orders are live — only meaningful for "today".

      if (isViewingToday) {
        pendingRepairs =
            repairProvider.repairs.where((r) => r.status != "done").length;
        pendingCustomOrders = customOrderProvider.orders
            .where((o) => o.status != "completed")
            .length;
      } else {
        pendingRepairs = 0;
        pendingCustomOrders = 0;
      }

      /// ================= OVERALL FINANCIAL =================
      /// All-time shop totals — independent of the selected dashboard date.
      /// Profit = (sales revenue − cost of goods sold) − expenses.
      /// COGS uses each sold line's inventory [purchasePrice] × quantity.

      overallRevenue = 0;
      overallExpenses = 0;
      overallProfit = 0;

      for (final sale in saleProvider.sales) {
        overallRevenue += sale.totalAmount ?? 0;
      }

      for (final e in expenseProvider.expenses) {
        overallExpenses += e.amount ?? 0;
      }

      final purchaseById = <int, double>{
        for (final item in inventoryProvider.items)
          if (item.id != null) item.id!: item.purchasePrice,
      };

      double cogs = 0;
      final allLines = await saleProvider.getAllSaleItems();
      for (final line in allLines) {
        final itemId = line.itemId;
        if (itemId == null) continue;
        final unitCost = purchaseById[itemId] ?? 0;
        cogs += unitCost * (line.quantity ?? 1);
      }

      overallProfit = overallRevenue - cogs - overallExpenses;

      /// ================= LATEST SALES =================
      /// For a past day, show that day's sales; otherwise newest overall.

      if (isViewingToday) {
        latestSales = saleProvider.sales.take(5).toList();
        topSellingItems = saleProvider.sales.take(5).toList();
      } else {
        final daySales = saleProvider.sales
            .where((s) => _isOnSelectedDay(s.createdOn))
            .toList();
        latestSales = daySales.take(5).toList();
        topSellingItems = daySales.take(5).toList();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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
      stat.purchaseValue += item.purchasePrice * qty;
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

  /// Retail value on hand (sale price × quantity).
  double stockValue = 0;

  /// Cost basis on hand (purchase price × quantity).
  double purchaseValue = 0;

  /// Products with fewer than three pieces left.
  int lowStockCount = 0;
}
