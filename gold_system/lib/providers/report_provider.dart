import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/services/local_report_service.dart';
import 'package:assan_jewel/models/report_models.dart';

class ReportProvider extends ChangeNotifier {
  final LocalReportService _service = LocalReportService();

  bool isLoading = false;

  DateTime startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime endDate = DateTime.now();

  /// ---------------- STRONGLY TYPED VARIABLES ----------------
  List<SalesSummaryReport> salesSummary = [];
  List<SalesItemReport> salesItems = [];
  List<PaymentReport> payments = [];
  List<OldGoldReport> oldGold = [];
  List<ExchangeReport> exchanges = [];
  List<InventoryStockReport> inventoryStock = [];
  List<InventoryMovementReport> inventoryMovement = [];
  List<ExpenseReport> expenses = [];
  List<CustomerPurchaseReport> customerPurchases = [];
  List<CustomerBalanceReport> customerBalances = [];

  GoldMovementReport goldMovement = GoldMovementReport(
    sold: 0,
    purchased: 0,
    exchanged: 0,
  );
  ProfitReport profit = ProfitReport(revenue: 0, expenses: 0, profit: 0);

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  Future<void> loadAllReports() async {
    isLoading = true;
    notifyListeners();

    final userId = await _getUserId();

    salesSummary = await _service.salesSummary(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    salesItems = await _service.salesItems(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    payments = await _service.payments(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    oldGold = await _service.oldGold(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    exchanges = await _service.exchanges(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    goldMovement = await _service.goldMovement(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    inventoryStock = await _service.inventoryStock(userId: userId);
    inventoryMovement = await _service.inventoryMovement(userId: userId);
    expenses = await _service.expenses(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    profit = await _service.profit(
      start: startDate,
      end: endDate,
      userId: userId,
    );
    customerPurchases = await _service.customerPurchases(userId: userId);
    customerBalances = await _service.customerBalances(userId: userId);

    isLoading = false;
    notifyListeners();
  }

  void setDateRange(DateTime start, DateTime end) {
    startDate = start;
    endDate = end;

    loadAllReports();
  }
}
