import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/gold_calc.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/customer_model.dart';
import 'package:assan_jewel/models/jewellery_item_model.dart';
import 'package:assan_jewel/models/payment_model.dart';
import 'package:assan_jewel/models/sale_item_model.dart';
import 'package:assan_jewel/models/sale_model.dart';
import 'package:assan_jewel/models/setting_model.dart';
import 'package:assan_jewel/providers/inventory_provider.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/screens/sales/sales_history_screen.dart';
import 'package:assan_jewel/services/local_sales_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_sales_service.dart';

class SaleProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  late final InventoryProvider inventoryProvider;

  SaleProvider(this.subscriptionProvider, this.inventoryProvider);

  final LocalSalesService _localService = LocalSalesService();
  final RemoteSalesService _remoteService = RemoteSalesService();

  bool _isLoading = false;
  String? _errorMessage;
  List<SaleModel> _sales = [];
  List<SaleModel> _filteredSales = [];
  List<PaymentModel> _allPayments = [];
  List<PaymentModel> _filteredPayments = [];
  final List<SaleItemModel> _cartItems = [];
  double _goldRate = 0;
  double _rate24k = 0;
  String _purity = GoldCalc.defaultPurity;
  int? _selectedCustomerId;
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<SaleModel> get sales => _sales;
  List<SaleModel> get filteredSales => _filteredSales;
  List<PaymentModel> get allPayments => _allPayments;
  List<PaymentModel> get filteredPayments => _filteredPayments;
  List<SaleItemModel> get cartItems => _cartItems;

  /// Per-gram rate currently applied to the cart, for [purity].
  double get goldRate => _goldRate;

  /// Today's 24K rate, stamped onto the sale so the receipt can print it.
  double get rate24k => _rate24k;

  /// Purity the cart is priced at. Defaults to 24K.
  String get purity => _purity;

  int? get selectedCustomerId => _selectedCustomerId;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// SET GOLD RATE
  ///
  /// Kept for callers that only know a number. Prefer [setPurity], which
  /// keeps the rate and the purity label in step.
  void setGoldRate(double rate, {double? rate24k}) {
    _goldRate = rate;
    if (rate24k != null) _rate24k = rate24k;
    _repriceCart();
    notifyListeners();
  }

  /// Switches the cart to [purity] at [ratePerGram] and re-prices every
  /// line already in it, so changing the karat mid-sale cannot leave the
  /// cart holding prices from the previous rate.
  void setPurity(String purity, double ratePerGram, {double? rate24k}) {
    _purity = purity;
    _goldRate = ratePerGram;
    if (rate24k != null) _rate24k = rate24k;
    _repriceCart();
    notifyListeners();
  }

  /// SET CUSTOMER
  void setCustomer(int? id) {
    _selectedCustomerId = id;
    notifyListeners();
  }

  /// PRICE CALCULATION
  ///
  /// Thin wrapper over [GoldCalc.priceLine] using the cart's current rate.
  PricedLine priceLine({
    required double netWeight,
    required double wastageGrams,
    required String? makingChargeType,
    required double makingCharge,
    required double stonePrice,
    int quantity = 1,
  }) {
    return GoldCalc.priceLine(
      netWeight: netWeight,
      wastageGrams: wastageGrams,
      ratePerGram: _goldRate,
      makingChargeType: makingChargeType,
      makingCharge: makingCharge,
      stonePrice: stonePrice,
      quantity: quantity,
    );
  }

  /// CART ADD
  ///
  /// Takes the whole [item] rather than loose numbers so the line can
  /// carry the piece's making-charge *type* and polish/wastage — a
  /// per-gram making charge used to be added as a flat amount.
  void addItemToCart({
    required JewelleryItemModel item,
    required double netWeight,
    double? wastageGrams,
    int quantity = 1,
  }) {
    if (item.id == null) return;
    final wastage = wastageGrams ?? item.wastageGrams;
    final existingIndex = _cartItems.indexWhere((e) => e.itemId == item.id);

    if (existingIndex != -1) {
      final existing = _cartItems[existingIndex];
      _cartItems[existingIndex] = _buildLine(
        item: item,
        netWeight: existing.effectiveNetWeight + netWeight,
        wastageGrams: (existing.wastageGrams ?? 0) + wastage,
        quantity: (existing.quantity ?? 1) + quantity,
        id: existing.id,
        saleId: existing.saleId,
      );
    } else {
      _cartItems.add(
        _buildLine(
          item: item,
          netWeight: netWeight,
          wastageGrams: wastage,
          quantity: quantity,
        ),
      );
    }

    notifyListeners();
  }

  /// UPDATE CART ITEM
  void updateCartItem(int index, double netWeight, {double? wastageGrams}) {
    if (index < 0 || index >= _cartItems.length) return;

    final item = _cartItems[index];
    final priced = GoldCalc.priceLine(
      netWeight: netWeight,
      wastageGrams: wastageGrams ?? item.wastageGrams ?? 0,
      ratePerGram: _goldRate,
      makingChargeType: item.makingChargeType,
      makingCharge: item.unitMakingCharge,
      stonePrice: item.unitStonePrice,
      quantity: item.quantity ?? 1,
    );

    _cartItems[index] = _applyPricing(item, priced);
    notifyListeners();
  }

  /// REMOVE ITEM
  void removeItemFromCart(int index) {
    if (index < 0 || index >= _cartItems.length) return;
    _cartItems.removeAt(index);
    notifyListeners();
  }

  /// CLEAR CART
  void clearCart() {
    _cartItems.clear();
    notifyListeners();
  }

  /// Re-prices every line at the current [goldRate]. Called whenever the
  /// rate or purity changes so the cart never mixes two rates.
  void _repriceCart() {
    for (var i = 0; i < _cartItems.length; i++) {
      final line = _cartItems[i];
      final priced = GoldCalc.priceLine(
        netWeight: line.effectiveNetWeight,
        wastageGrams: line.wastageGrams ?? 0,
        ratePerGram: _goldRate,
        makingChargeType: line.makingChargeType,
        makingCharge: line.unitMakingCharge,
        stonePrice: line.unitStonePrice,
        quantity: line.quantity ?? 1,
      );
      _cartItems[i] = _applyPricing(line, priced);
    }
  }

  SaleItemModel _buildLine({
    required JewelleryItemModel item,
    required double netWeight,
    required double wastageGrams,
    required int quantity,
    int? id,
    int? saleId,
  }) {
    final priced = GoldCalc.priceLine(
      netWeight: netWeight,
      wastageGrams: wastageGrams,
      ratePerGram: _goldRate,
      makingChargeType: item.makingChargeType,
      makingCharge: item.makingCharge,
      stonePrice: item.stonePrice,
      quantity: quantity,
    );

    return SaleItemModel(
      id: id,
      saleId: saleId,
      itemId: item.id,
      makingChargeType: item.makingChargeType,
      unitMakingCharge: item.makingCharge,
      unitStonePrice: item.stonePrice,
      purity: item.purity ?? _purity,
      weight: priced.totalWeight,
      netWeight: priced.netWeight,
      wastageGrams: priced.wastageGrams,
      totalWeight: priced.totalWeight,
      ratePerGram: priced.ratePerGram,
      goldValue: priced.goldValue,
      makingCharge: priced.makingCharge,
      stonePrice: priced.stonePrice,
      price: priced.lineTotal,
      quantity: priced.quantity,
    );
  }

  SaleItemModel _applyPricing(SaleItemModel line, PricedLine priced) {
    return line.copyWith(
      weight: priced.totalWeight,
      netWeight: priced.netWeight,
      wastageGrams: priced.wastageGrams,
      totalWeight: priced.totalWeight,
      ratePerGram: priced.ratePerGram,
      goldValue: priced.goldValue,
      makingCharge: priced.makingCharge,
      stonePrice: priced.stonePrice,
      price: priced.lineTotal,
      quantity: priced.quantity,
    );
  }

  /// TOTAL
  double calculateTotal() {
    double total = 0;
    for (final item in _cartItems) {
      total += item.price ?? 0;
    }
    return total;
  }

  /// TOTAL ITEMS COUNT
  int get totalItems {
    int count = 0;
    for (final item in _cartItems) {
      count += item.quantity ?? 1;
    }
    return count;
  }

  /// REMAINING AMOUNT
  double calculateRemaining(double finalAmount, double paymentAmount) {
    return finalAmount - paymentAmount;
  }

  /// LOAD SALES
  Future<void> loadSales() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _sales = await _localService.getSales();
      } else {
        final result = await _remoteService.getSales();
        _sales = result.map((e) => SaleModel.fromJson(e)).toList();
      }
      _filteredSales = _sales;
    } catch (e) {
      _errorMessage = "Failed to load sales: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// CREATE SALE
  Future<bool> createSale({
    required SaleModel sale,
    required List<PaymentModel> payments,
  }) async {
    try {
      final userId = await _getUserId();
      // Freeze the rates the sale was priced at onto the row. Without this
      // a re-print later revalues the invoice at whatever the rate is that
      // day, which is exactly what the receipt must not do.
      final saleWithUserId = sale.copyWith(
        userId: userId,
        goldRate24k: sale.goldRate24k ?? _rate24k,
        goldRateUsed: sale.goldRateUsed ?? _goldRate,
      );

      if (PlatformHelper.isDesktop) {
        /// LOCAL SALE CREATE
        final saleId = await _localService.createSale(
          sale: saleWithUserId,
          items: _cartItems,
          payments: payments,
        );

        /// UPDATE INVENTORY
        for (final cartItem in _cartItems) {
          try {
            final item = inventoryProvider.items.firstWhere(
              (i) => i.id == cartItem.itemId,
            );
            final soldQty = cartItem.quantity ?? 1;
            final newQty = (item.quantity) - soldQty;
            final updatedItem = item.copyWith(
              quantity: newQty < 0 ? 0 : newQty,
            );

            await inventoryProvider.updateItem(updatedItem);
            await inventoryProvider.createSaleLog(
              itemId: cartItem.itemId!,
              quantity: soldQty,
              weight: cartItem.weight!,
              referenceId: saleId,
            );
          } catch (e) {
            debugPrint("❌ Inventory update error: $e");
          }
        }

        /// SERVER SYNC
        if (await _canSync()) {
          try {
            final payload = {
              ...saleWithUserId.toJson(),
              "items": _cartItems.map((e) => e.toJson()).toList(),
              "payments": payments.map((e) => e.toJson()).toList(),
            };

            final response = await _remoteService.createSale(payload);
            final serverSale = response['sale'];

            if (serverSale != null) {
              await _localService.updateServerId(saleId, serverSale['id']);
              await _localService.updateSyncStatus(saleId, 1);
              await _localService.markSaleItemsSynced(saleId);
              await _localService.markPaymentsSynced(saleId);
            }
          } catch (e) {
            debugPrint("❌ Sale sync failed: $e");
          }
        }
      } else {
        /// MOBILE — directly to server
        final payload = {
          ...saleWithUserId.toJson(),
          "items": _cartItems.map((e) => e.toJson()).toList(),
          "payments": payments.map((e) => e.toJson()).toList(),
        };

        await _remoteService.createSale(payload);

        /// UPDATE INVENTORY (mobile — remote)
        for (final cartItem in _cartItems) {
          try {
            final item = inventoryProvider.items.firstWhere(
              (i) => i.id == cartItem.itemId,
            );
            final soldQty = cartItem.quantity ?? 1;
            final newQty = (item.quantity) - soldQty;
            final updatedItem = item.copyWith(
              quantity: newQty < 0 ? 0 : newQty,
            );
            await inventoryProvider.updateItem(updatedItem);
          } catch (e) {
            debugPrint("❌ Inventory update error: $e");
          }
        }
      }

      await inventoryProvider.loadItems();
      clearCart();
      await loadSales();

      return true;
    } catch (e) {
      debugPrint("❌ SALE CREATION FAILED: $e");
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE SALE
  Future<bool> deleteSale(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final sale = await _localService.getSaleById(id);
        if (await _canSync() && sale?.serverId != null) {
          await _remoteService.deleteSale(sale!.serverId!);
        }
        await _localService.deleteSale(id);
      } else {
        await _remoteService.deleteSale(id);
      }

      await loadSales();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SEARCH
  void setSearchQuery(String query, List<CustomerModel> customers) {
    _searchQuery = query.toLowerCase();

    if (_searchQuery.isEmpty) {
      _filteredSales = _sales;
    } else {
      _filteredSales = _sales.where((sale) {
        final invoiceMatch = (sale.invoiceNumber ?? "").toLowerCase().contains(
          _searchQuery,
        );

        String customerName = "";
        try {
          final customer = customers.firstWhere((c) => c.id == sale.customerId);
          customerName = customer.name.toLowerCase();
        } catch (_) {}

        return invoiceMatch || customerName.contains(_searchQuery);
      }).toList();
    }

    notifyListeners();
  }

  /// GET SALE ITEMS
  Future<List<SaleItemModel>> getSaleItems(int saleId) async {
    if (PlatformHelper.isDesktop) {
      return await _localService.getSaleItems(saleId);
    } else {
      final result = await _remoteService.getSaleDetails(saleId);
      final items = result['items'] as List? ?? [];
      return items.map((e) => SaleItemModel.fromJson(e)).toList();
    }
  }

  /// Every sale line across all loaded sales (desktop: one SQLite query;
  /// mobile: parallel detail fetches). Used for overall COGS / profit.
  Future<List<SaleItemModel>> getAllSaleItems() async {
    if (PlatformHelper.isDesktop) {
      return await _localService.getAllSaleItems();
    }
    final ids = sales.map((s) => s.id).whereType<int>().toList();
    if (ids.isEmpty) return [];
    final lists = await Future.wait(ids.map(getSaleItems));
    return lists.expand((e) => e).toList();
  }

  /// GET PAYMENTS
  Future<List<PaymentModel>> getPayments(int saleId) async {
    if (PlatformHelper.isDesktop) {
      return await _localService.getPayments(saleId);
    } else {
      final result = await _remoteService.getSaleDetails(saleId);
      final payments = result['payments'] as List? ?? [];
      return payments.map((e) => PaymentModel.fromJson(e)).toList();
    }
  }

  /// SYNC UNSYNCED SALES (Desktop Only)
  Future<void> syncUnsyncedSales() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedSales();

    for (final localSale in unsynced) {
      final sale = await _localService.getSaleById(localSale.id!);
      if (sale == null) continue;

      final items = await _localService.getSaleItems(localSale.id!);
      final payments = await _localService.getPayments(localSale.id!);

      try {
        if (sale.serverId == null) {
          final response = await _remoteService.createSale({
            ...sale.toJson(),
            "items": items.map((e) => e.toJson()).toList(),
            "payments": payments.map((e) => e.toJson()).toList(),
          });

          final serverSale = response['sale'];
          if (serverSale != null) {
            await _localService.updateServerId(sale.id!, serverSale['id']);
          }
        }

        await _localService.updateSyncStatus(sale.id!, 1);
      } catch (e) {
        debugPrint("❌ Sale sync failed: $e");
      }
    }

    await loadSales();
  }

  /// GET SALE RECEIPT
  Future<SaleReceiptViewModel?> getSaleReceipt(
    int saleId,
    SettingsModel? settings,
  ) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final sale = await _localService.getSaleById(saleId);
        if (sale == null) return null;

        final items = await _localService.getSaleItems(saleId);
        final payments = await _localService.getPayments(saleId);

        return SaleReceiptViewModel(
          sale: sale,
          items: items,
          payments: payments,
          shop: settings,
        );
      } else {
        final result = await _remoteService.getSaleDetails(saleId);
        final sale = SaleModel.fromJson(result['sale']);
        final items = (result['items'] as List? ?? [])
            .map((e) => SaleItemModel.fromJson(e))
            .toList();
        final payments = (result['payments'] as List? ?? [])
            .map((e) => PaymentModel.fromJson(e))
            .toList();

        return SaleReceiptViewModel(
          sale: sale,
          items: items,
          payments: payments,
          shop: settings,
        );
      }
    } catch (e) {
      debugPrint("Receipt load error: $e");
      return null;
    }
  }

  /// LOAD PAYMENTS
  Future<void> loadPayments() async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _allPayments = await _localService.getAllPayments();
      } else {
        final salesResult = await _remoteService.getSales();
        final List<PaymentModel> allPayments = [];

        for (final saleJson in salesResult) {
          final sale = SaleModel.fromJson(saleJson);
          if (sale.id != null) {
            try {
              final details = await _remoteService.getSaleDetails(sale.id!);
              final payments = (details['payments'] as List? ?? [])
                  .map((e) => PaymentModel.fromJson(e))
                  .toList();
              allPayments.addAll(payments);
            } catch (_) {}
          }
        }

        _allPayments = allPayments;
      }
      _filteredPayments = _allPayments;
      notifyListeners();
    } catch (e) {
      debugPrint("Load payments error: $e");
    }
  }

  /// PAYMENT SEARCH
  void setPaymentSearchQuery(String query) {
    final q = query.toLowerCase();

    if (q.isEmpty) {
      _filteredPayments = _allPayments;
    } else {
      _filteredPayments = _allPayments.where((payment) {
        final method = payment.method?.toLowerCase() ?? "";
        final amount = payment.amount?.toString() ?? "";
        final date = payment.paymentDate?.toLowerCase() ?? "";
        return method.contains(q) || amount.contains(q) || date.contains(q);
      }).toList();
    }

    notifyListeners();
  }

  /// DELETE PAYMENT
  Future<void> deletePayment(int id) async {
    try {
      if (PlatformHelper.isDesktop) {
        await _localService.deletePayment(id);
        await loadPayments();
      } else {
        debugPrint("⚠️ deletePayment not supported on mobile without endpoint.");
      }
    } catch (e) {
      debugPrint("Delete payment error: $e");
    }
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}