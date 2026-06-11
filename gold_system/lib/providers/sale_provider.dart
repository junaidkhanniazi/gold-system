import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/customer_model.dart';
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
  int? _selectedCustomerId;
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<SaleModel> get sales => _sales;
  List<SaleModel> get filteredSales => _filteredSales;
  List<PaymentModel> get allPayments => _allPayments;
  List<PaymentModel> get filteredPayments => _filteredPayments;
  List<SaleItemModel> get cartItems => _cartItems;
  double get goldRate => _goldRate;
  int? get selectedCustomerId => _selectedCustomerId;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// SET GOLD RATE
  void setGoldRate(double rate) {
    _goldRate = rate;
    notifyListeners();
  }

  /// SET CUSTOMER
  void setCustomer(int? id) {
    _selectedCustomerId = id;
    notifyListeners();
  }

  /// PRICE CALCULATION
  double calculateItemPrice({
    required double weight,
    required double makingCharge,
    required double stonePrice,
  }) {
    return (_goldRate * weight) + makingCharge + stonePrice;
  }

  /// CART ADD
  void addItemToCart({
    required int itemId,
    required double weight,
    required double makingCharge,
    required double stonePrice,
  }) {
    final existingIndex = _cartItems.indexWhere((e) => e.itemId == itemId);

    final price = calculateItemPrice(
      weight: weight,
      makingCharge: makingCharge,
      stonePrice: stonePrice,
    );

    if (existingIndex != -1) {
      final existingItem = _cartItems[existingIndex];
      _cartItems[existingIndex] = existingItem.copyWith(
        quantity: (existingItem.quantity ?? 1) + 1,
        weight: (existingItem.weight ?? 0) + weight,
        price: (existingItem.price ?? 0) + price,
      );
    } else {
      _cartItems.add(
        SaleItemModel(
          itemId: itemId,
          weight: weight,
          makingCharge: makingCharge,
          stonePrice: stonePrice,
          price: price,
          quantity: 1,
        ),
      );
    }

    notifyListeners();
  }

  /// UPDATE CART ITEM
  void updateCartItem(int index, double weight) {
    if (index < 0 || index >= _cartItems.length) return;

    final item = _cartItems[index];
    final newPrice = calculateItemPrice(
      weight: weight,
      makingCharge: item.makingCharge ?? 0,
      stonePrice: item.stonePrice ?? 0,
    );

    _cartItems[index] = item.copyWith(weight: weight, price: newPrice);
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
      final saleWithUserId = sale.copyWith(userId: userId);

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