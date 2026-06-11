import '../../models/category_model.dart';
import '../../models/customer_model.dart';
import '../../models/exchange_model.dart';
import '../../models/expense_model.dart';
import '../../models/inventory_log_model.dart';
import '../../models/jewellery_item_model.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../models/payment_model.dart';
import '../../models/report_models.dart';
import '../../models/sale_item_model.dart';
import '../../models/sale_model.dart';

/// In-memory equivalent of desktop `LocalReportService`. Mobile is
/// online-only so there's no local SQLite to query — instead we compute
/// the same report rows from data the providers already hold.
///
/// All inputs are read-only snapshots; this class never mutates them.
class MobileReportComputer {
  MobileReportComputer({
    required this.sales,
    required this.saleItems,
    required this.payments,
    required this.oldGold,
    required this.exchanges,
    required this.inventory,
    required this.inventoryLogs,
    required this.expenses,
    required this.customers,
    required this.categories,
    required this.start,
    required this.end,
  });

  final List<SaleModel> sales;
  final List<SaleItemModel> saleItems;
  final List<PaymentModel> payments;
  final List<OldGoldPurchaseModel> oldGold;
  final List<ExchangeModel> exchanges;
  final List<JewelleryItemModel> inventory;
  final List<InventoryLogModel> inventoryLogs;
  final List<ExpenseModel> expenses;
  final List<CustomerModel> customers;
  final List<CategoryModel> categories;
  final DateTime start;
  final DateTime end;

  // ── Helpers ──────────────────────────────────────────────────────────
  DateTime get _startMidnight =>
      DateTime(start.year, start.month, start.day);
  DateTime get _endExclusive =>
      DateTime(end.year, end.month, end.day).add(const Duration(days: 1));

  bool _inRange(String? raw) {
    if (raw == null || raw.isEmpty) return false;
    DateTime? dt;
    try {
      dt = DateTime.parse(raw);
    } catch (_) {
      return false;
    }
    return !dt.isBefore(_startMidnight) && dt.isBefore(_endExclusive);
  }

  String? _customerName(int? customerId) {
    if (customerId == null) return null;
    try {
      return customers.firstWhere((c) => c.id == customerId).name;
    } catch (_) {
      return null;
    }
  }

  String? _itemName(int? itemId) {
    if (itemId == null) return null;
    try {
      return inventory.firstWhere((i) => i.id == itemId).name;
    } catch (_) {
      return null;
    }
  }

  String? _categoryName(int? categoryId) {
    if (categoryId == null) return null;
    try {
      return categories.firstWhere((c) => c.id == categoryId).name;
    } catch (_) {
      return null;
    }
  }

  // ── Reports ──────────────────────────────────────────────────────────

  List<SalesSummaryReport> salesSummary() {
    return sales.where((s) => _inRange(s.createdOn)).map((s) {
      return SalesSummaryReport(
        invoiceNumber: s.invoiceNumber,
        customer: _customerName(s.customerId) ?? 'Walk-in',
        totalAmount: s.totalAmount ?? 0,
        discount: s.discount ?? 0,
        finalAmount: s.finalAmount ?? 0,
        paymentStatus: s.paymentStatus,
        paymentMethod: s.paymentMethod,
        createdOn: s.createdOn,
      );
    }).toList();
  }

  List<SalesItemReport> salesItems() {
    final saleByInvoice = <int, SaleModel>{
      for (final s in sales)
        if (s.id != null) s.id!: s,
    };
    return saleItems.where((line) {
      final sale = saleByInvoice[line.saleId];
      return sale != null && _inRange(sale.createdOn);
    }).map((line) {
      final sale = saleByInvoice[line.saleId];
      JewelleryItemModel? item;
      try {
        item = inventory.firstWhere((i) => i.id == line.itemId);
      } catch (_) {}
      return SalesItemReport(
        itemName: item?.name,
        category: _categoryName(item?.categoryId),
        weight: line.weight ?? 0,
        makingCharge: line.makingCharge ?? 0,
        stonePrice: line.stonePrice ?? 0,
        price: line.price ?? 0,
        quantity: line.quantity ?? 1,
        invoiceNumber: sale?.invoiceNumber,
        createdOn: sale?.createdOn,
      );
    }).toList();
  }

  List<PaymentReport> paymentsReport() {
    return payments.where((p) {
      final date = p.paymentDate ?? p.createdOn;
      return _inRange(date);
    }).map((p) {
      SaleModel? sale;
      try {
        sale = sales.firstWhere((s) => s.id == p.saleId);
      } catch (_) {}
      return PaymentReport(
        invoiceNumber: sale?.invoiceNumber,
        customer: _customerName(sale?.customerId) ?? 'Walk-in',
        method: p.method,
        amount: p.amount ?? 0,
        paymentDate: p.paymentDate ?? p.createdOn,
      );
    }).toList();
  }

  List<OldGoldReport> oldGoldReport() {
    return oldGold.where((p) => _inRange(p.createdOn)).map((p) {
      return OldGoldReport(
        customer: _customerName(p.customerId) ?? 'Walk-in',
        grossWeight: p.grossWeight ?? 0,
        stoneWeight: p.stoneWeight ?? 0,
        netWeight: p.netWeight ?? 0,
        finalWeight: p.finalWeight ?? 0,
        rateUsed: p.rateUsed ?? 0,
        totalPaid: p.totalPaid ?? 0,
        createdOn: p.createdOn,
      );
    }).toList();
  }

  List<ExchangeReport> exchangeReport() {
    return exchanges.where((e) => _inRange(e.createdOn)).map((e) {
      return ExchangeReport(
        customer: _customerName(e.customerId) ?? 'Walk-in',
        oldGoldWeight: e.oldGoldWeight ?? 0,
        oldGoldRate: e.oldGoldRate ?? 0,
        oldGoldValue: e.oldGoldValue ?? 0,
        newItemPrice: e.newItemPrice ?? 0,
        balanceAmount: e.balanceAmount ?? 0,
        createdOn: e.createdOn,
      );
    }).toList();
  }

  List<InventoryStockReport> inventoryStock() {
    return inventory.map((i) {
      return InventoryStockReport(
        name: i.name,
        category: _categoryName(i.categoryId),
        purity: i.purity,
        grossWeight: i.grossWeight,
        netWeight: i.netWeight,
        quantity: i.quantity,
        purchasePrice: i.purchasePrice,
        stockValue: i.purchasePrice * i.quantity,
      );
    }).toList();
  }

  List<InventoryMovementReport> inventoryMovement() {
    return inventoryLogs.where((l) => _inRange(l.createdOn)).map((l) {
      return InventoryMovementReport(
        item: _itemName(l.itemId),
        action: l.action,
        quantity: l.quantity,
        weight: l.weight,
        referenceId: l.referenceId,
        createdOn: l.createdOn,
      );
    }).toList();
  }

  List<ExpenseReport> expensesReport() {
    return expenses.where((e) => _inRange(e.expenseDate)).map((e) {
      return ExpenseReport(
        title: e.title,
        category: e.category,
        amount: e.amount ?? 0,
        expenseDate: e.expenseDate,
      );
    }).toList();
  }

  List<CustomerPurchaseReport> customerPurchases() {
    final byCustomer = <int, List<SaleModel>>{};
    for (final s in sales) {
      if (s.customerId == null || !_inRange(s.createdOn)) continue;
      (byCustomer[s.customerId!] ??= []).add(s);
    }
    return byCustomer.entries.map((entry) {
      final cust = customers.firstWhere(
        (c) => c.id == entry.key,
        orElse: () => CustomerModel(
          name: 'Walk-in',
          phone: '',
          createdOn: '',
        ),
      );
      final totalAmount = entry.value.fold<double>(
        0,
        (sum, s) => sum + (s.finalAmount ?? 0),
      );
      final lastSale = entry.value
          .map((s) => s.createdOn ?? '')
          .where((d) => d.isNotEmpty)
          .fold<String>(
              '', (latest, d) => d.compareTo(latest) > 0 ? d : latest);
      return CustomerPurchaseReport(
        name: cust.name,
        totalPurchases: entry.value.length,
        totalAmount: totalAmount,
        lastPurchase: lastSale.isEmpty ? null : lastSale,
      );
    }).toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
  }

  List<CustomerBalanceReport> customerBalances() {
    final paidPerSale = <int, double>{};
    for (final p in payments) {
      if (p.saleId == null) continue;
      paidPerSale[p.saleId!] =
          (paidPerSale[p.saleId!] ?? 0) + (p.amount ?? 0);
    }
    final byCustomer = <int, _BalanceAccumulator>{};
    for (final s in sales) {
      if (s.customerId == null) continue;
      final entry =
          byCustomer.putIfAbsent(s.customerId!, () => _BalanceAccumulator());
      entry.totalSales += s.finalAmount ?? 0;
      entry.totalPaid += paidPerSale[s.id ?? -1] ?? 0;
    }
    return byCustomer.entries
        .map((e) {
          final cust = customers.firstWhere(
            (c) => c.id == e.key,
            orElse: () => CustomerModel(
              name: 'Walk-in',
              phone: '',
              createdOn: '',
            ),
          );
          return CustomerBalanceReport(
            name: cust.name,
            totalSales: e.value.totalSales,
            totalPaid: e.value.totalPaid,
            remainingBalance: e.value.totalSales - e.value.totalPaid,
          );
        })
        .where((r) => r.remainingBalance.abs() > 0.001 || r.totalSales > 0)
        .toList()
      ..sort((a, b) => b.remainingBalance.compareTo(a.remainingBalance));
  }

  ProfitReport profit() {
    final revenue = sales
        .where((s) => _inRange(s.createdOn))
        .fold<double>(0, (sum, s) => sum + (s.finalAmount ?? 0));
    final exp = expenses
        .where((e) => _inRange(e.expenseDate))
        .fold<double>(0, (sum, e) => sum + (e.amount ?? 0));
    return ProfitReport(
      revenue: revenue,
      expenses: exp,
      profit: revenue - exp,
    );
  }

  GoldMovementReport goldMovement() {
    final sold = saleItems
        .where((line) {
          try {
            final s = sales.firstWhere((s) => s.id == line.saleId);
            return _inRange(s.createdOn);
          } catch (_) {
            return false;
          }
        })
        .fold<double>(0, (sum, line) => sum + (line.weight ?? 0));
    final purchased = oldGold
        .where((p) => _inRange(p.createdOn))
        .fold<double>(0, (sum, p) => sum + (p.finalWeight ?? 0));
    final exchanged = exchanges
        .where((e) => _inRange(e.createdOn))
        .fold<double>(0, (sum, e) => sum + (e.oldGoldWeight ?? 0));
    return GoldMovementReport(
      sold: sold,
      purchased: purchased,
      exchanged: exchanged,
    );
  }
}

class _BalanceAccumulator {
  double totalSales = 0;
  double totalPaid = 0;
}
