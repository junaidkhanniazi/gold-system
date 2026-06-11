import 'package:assan_jewel/services/customer_local_service.dart';
import 'package:assan_jewel/services/local_karigar_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/custom_order.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_custom_order_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_custom_order_service.dart';

class CustomOrderProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  CustomOrderProvider(this.subscriptionProvider);

  final LocalCustomOrderService _localService = LocalCustomOrderService();
  final RemoteCustomOrderService _remoteService = RemoteCustomOrderService();
  final LocalCustomerService _localCustomerService = LocalCustomerService();
  final LocalKarigarService _localKarigarService = LocalKarigarService();

  bool _isLoading = false;
  String? _errorMessage;
  List<CustomOrderModel> _orders = [];
  List<CustomOrderModel> _filteredOrders = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CustomOrderModel> get orders => _orders;
  List<CustomOrderModel> get filteredOrders => _filteredOrders;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// LOAD
  Future<void> loadOrders() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        debugPrint("💻 Loading orders from LOCAL DB...");
        _orders = await _localService.getOrders();
      } else {
        debugPrint("🌐 Loading orders from API...");

        final List result = await _remoteService.getOrders();

        debugPrint("📦 RAW ORDERS: $result");
        debugPrint("📊 Length: ${result.length}");

        _orders = result
            .map((e) {
              try {
                debugPrint("🔍 Parsing order: $e");
                return CustomOrderModel.fromJson(e);
              } catch (err) {
                debugPrint("❌ Order parse error: $err");
                return null;
              }
            })
            .whereType<CustomOrderModel>()
            .toList();
      }

      _filteredOrders = _orders;

      debugPrint("✅ FINAL Orders Loaded: ${_orders.length}");
    } catch (e, stack) {
      debugPrint("❌ LOAD ORDERS ERROR: $e");
      debugPrint('$stack');
      _errorMessage = "Failed to load orders: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addOrder(CustomOrderModel order) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        /// 🔥 STEP 1: FETCH LOCAL CUSTOMER
        final localCustomer = await _localCustomerService.getCustomerById(
          order.customerId!,
        );

        if (localCustomer?.serverId == null) {
          throw Exception("Customer not synced yet");
        }

        /// 🔥 STEP 2: FETCH LOCAL KARIGAR
        final localKarigar = await _localKarigarService.getKarigarById(
          order.karigarId!,
        );

        if (localKarigar?.serverId == null) {
          throw Exception("Karigar not synced yet");
        }

        /// 🔥 LOCAL SAVE
        final localOrder = order.copyWith(
          userId: userId,
          customerId: order.customerId,
          karigarId: order.karigarId,
        );

        final insertedId = await _localService.createOrder(localOrder);

        /// 🔥 SERVER SAVE
        if (await _canSync()) {
          final serverPayload = order.copyWith(
            userId: userId,
            customerId: localCustomer!.serverId,
            karigarId: localKarigar!.serverId,
          );

          final response = await _remoteService.createOrder(
            serverPayload.toJson(),
          );

          final serverOrder = response['order'];

          if (serverOrder != null) {
            await _localService.updateServerId(insertedId, serverOrder['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        /// MOBILE
        final orderWithUserId = order.copyWith(userId: userId);
        await _remoteService.createOrder(orderWithUserId.toJson());
      }

      await loadOrders();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateOrder(CustomOrderModel order) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getOrderById(order.id!);

        /// LOCAL UPDATE
        final updatedLocal = order.copyWith(
          createdOn: existing?.createdOn,
          userId: userId,
          customerId: order.customerId,
          karigarId: order.karigarId,
        );

        await _localService.updateOrder(updatedLocal);

        /// 🔥 MAP IDS
        final localCustomer = await _localCustomerService.getCustomerById(
          order.customerId!,
        );

        final localKarigar = await _localKarigarService.getKarigarById(
          order.karigarId!,
        );

        if (localCustomer?.serverId == null || localKarigar?.serverId == null) {
          throw Exception("Customer/Karigar not synced yet");
        }

        /// SERVER UPDATE
        if (await _canSync()) {
          final serverPayload = updatedLocal.copyWith(
            customerId: localCustomer!.serverId,
            karigarId: localKarigar!.serverId,
          );

          final fresh = await _localService.getOrderById(order.id!);

          if (fresh?.serverId != null) {
            await _remoteService.updateOrder(
              fresh!.serverId!,
              serverPayload.toJson(),
            );

            await _localService.updateSyncStatus(order.id!, 1);
          }
        }
      } else {
        /// MOBILE
        await _remoteService.updateOrder((order.serverId ?? order.id)!, order.toJson());
      }

      await loadOrders();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteOrder(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final order = await _localService.getOrderById(id);
        if (await _canSync() && order?.serverId != null) {
          await _remoteService.deleteOrder(order!.serverId!);
        }
        await _localService.deleteOrder(id);
      } else {
        await _remoteService.deleteOrder(id);
      }

      await loadOrders();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SEARCH
  void setSearchQuery(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredOrders = _orders;
    } else {
      _filteredOrders = _orders.where((order) {
        return (order.designDetails ?? "").toLowerCase().contains(
          query.toLowerCase(),
        );
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedOrders() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final unsynced = await _localService.getUnsyncedOrders();

    for (final localOrder in unsynced) {
      final order = await _localService.getOrderById(localOrder.id!);
      if (order == null) continue;

      try {
        if (order.serverId == null) {
          final response = await _remoteService.createOrder(order.toJson());
          final serverOrder = response['order'];

          if (serverOrder != null) {
            await _localService.updateServerId(order.id!, serverOrder['id']);
          }
        } else {
          await _remoteService.updateOrder((order.serverId ?? order.id)!, order.toJson());
        }

        await _localService.updateSyncStatus(order.id!, 1);
      } catch (e) {
        debugPrint("❌ Order sync failed: $e");
      }
    }

    await loadOrders();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }

  CustomOrderModel? findById(int? id) {
    try {
      return orders.firstWhere((o) => o.id == id);
    } catch (_) {
      return null;
    }
  }
}
