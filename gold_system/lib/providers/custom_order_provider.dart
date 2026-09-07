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
  ///
  /// Local write happens first and unconditionally. The previous version
  /// resolved the customer's and karigar's *server* ids up front and threw
  /// "not synced yet" when either was missing — which is the normal state
  /// of an offline-first desktop install and of every order with no
  /// karigar assigned, so nothing was ever saved. Server mirroring is now
  /// strictly best-effort: when it cannot run the row simply stays
  /// `isSynced = 0` for [syncUnsyncedOrders] to push later.
  Future<bool> addOrder(CustomOrderModel order) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createOrder(
          order.copyWith(userId: userId),
        );

        if (await _canSync()) {
          await _mirrorToServer(localId: insertedId, order: order, userId: userId);
        }
      } else {
        /// MOBILE
        await _remoteService.createOrder(order.copyWith(userId: userId).toJson());
      }

      await loadOrders();
      return true;
    } catch (e, stack) {
      debugPrint("❌ ADD ORDER FAILED: $e");
      debugPrint('$stack');
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Pushes a locally-saved order to the server, translating local FK ids
  /// to their server counterparts. Returns silently when a referenced
  /// customer/karigar has not been synced yet — the order stays pending
  /// rather than failing the user's save.
  Future<void> _mirrorToServer({
    required int localId,
    required CustomOrderModel order,
    required int userId,
  }) async {
    try {
      int? customerServerId;
      if (order.customerId != null) {
        customerServerId =
            (await _localCustomerService.getCustomerById(order.customerId!))
                ?.serverId;
        if (customerServerId == null) {
          debugPrint("⏸ Order $localId held back: customer not synced yet.");
          return;
        }
      }

      int? karigarServerId;
      if (order.karigarId != null) {
        karigarServerId =
            (await _localKarigarService.getKarigarById(order.karigarId!))
                ?.serverId;
        if (karigarServerId == null) {
          debugPrint("⏸ Order $localId held back: karigar not synced yet.");
          return;
        }
      }

      final response = await _remoteService.createOrder(
        order
            .copyWith(
              userId: userId,
              customerId: customerServerId,
              karigarId: karigarServerId,
            )
            .toJson(),
      );

      final serverOrder = response['order'];
      if (serverOrder != null) {
        await _localService.updateServerId(localId, serverOrder['id']);
        await _localService.updateSyncStatus(localId, 1);
      }
    } catch (e) {
      // Never fail the local save because the network did.
      debugPrint("⚠️ Custom order server mirror failed: $e");
    }
  }

  /// UPDATE
  ///
  /// Same shape as [addOrder]: local first, server best-effort.
  Future<bool> updateOrder(CustomOrderModel order) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getOrderById(order.id!);

        final updatedLocal = order.copyWith(
          createdOn: existing?.createdOn,
          userId: userId,
        );

        await _localService.updateOrder(updatedLocal);

        if (await _canSync()) {
          try {
            final fresh = await _localService.getOrderById(order.id!);
            if (fresh?.serverId == null) {
              // Never reached the server on create — push it now instead.
              await _mirrorToServer(
                localId: order.id!,
                order: updatedLocal,
                userId: userId,
              );
            } else {
              final customerServerId = order.customerId == null
                  ? null
                  : (await _localCustomerService
                          .getCustomerById(order.customerId!))
                      ?.serverId;
              final karigarServerId = order.karigarId == null
                  ? null
                  : (await _localKarigarService
                          .getKarigarById(order.karigarId!))
                      ?.serverId;

              if ((order.customerId != null && customerServerId == null) ||
                  (order.karigarId != null && karigarServerId == null)) {
                debugPrint("⏸ Order update held back: FK not synced yet.");
              } else {
                await _remoteService.updateOrder(
                  fresh!.serverId!,
                  updatedLocal
                      .copyWith(
                        customerId: customerServerId,
                        karigarId: karigarServerId,
                      )
                      .toJson(),
                );
                await _localService.updateSyncStatus(order.id!, 1);
              }
            }
          } catch (e) {
            debugPrint("⚠️ Custom order server update failed: $e");
          }
        }
      } else {
        /// MOBILE
        await _remoteService.updateOrder(
          (order.serverId ?? order.id)!,
          order.toJson(),
        );
      }

      await loadOrders();
      return true;
    } catch (e, stack) {
      debugPrint("❌ UPDATE ORDER FAILED: $e");
      debugPrint('$stack');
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
