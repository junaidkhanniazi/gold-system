import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/customer_model.dart';
import 'package:assan_jewel/models/old_gold_purchase_model.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_old_gold_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_old_gold_service.dart';

class OldGoldProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  OldGoldProvider(this.subscriptionProvider);

  final LocalOldGoldService _localService = LocalOldGoldService();
  final RemoteOldGoldService _remoteService = RemoteOldGoldService();

  bool _isLoading = false;
  String? _errorMessage;
  List<OldGoldPurchaseModel> _purchases = [];
  List<OldGoldPurchaseModel> _filteredPurchases = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<OldGoldPurchaseModel> get purchases => _purchases;
  List<OldGoldPurchaseModel> get filteredPurchases => _filteredPurchases;

  /// Net metal grams from all old-gold purchases still on record.
  /// Uses finalWeight (after deduction); falls back to netWeight.
  double get totalWeightOnHand => _purchases.fold<double>(
        0,
        (sum, p) => sum + (p.finalWeight ?? p.netWeight ?? 0),
      );

  /// What the shop paid for that old gold (cost basis).
  double get totalPaidOnHand => _purchases.fold<double>(
        0,
        (sum, p) => sum + (p.totalPaid ?? 0),
      );

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// INIT
  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _localService.init();
    }
  }

  /// LOAD
  Future<void> loadPurchases() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        await init();
        _purchases = await _localService.getPurchases();
      } else {
        final result = await _remoteService.getPurchases();
        _purchases = result
            .map((e) => OldGoldPurchaseModel.fromJson(e))
            .toList();
      }
      _filteredPurchases = _purchases;
    } catch (e) {
      _errorMessage = "Failed to load purchases: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// CREATE
  Future<bool> createPurchase(OldGoldPurchaseModel purchase) async {
    try {
      final userId = await _getUserId();
      final purchaseWithUserId = purchase.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final localId = await _localService.createPurchase(purchaseWithUserId);

        if (await _canSync()) {
          try {
            final response = await _remoteService.createPurchase(
              purchaseWithUserId.toJson(),
            );
            final serverPurchase = response['purchase'];

            if (serverPurchase != null) {
              await _localService.updateServerId(localId, serverPurchase['id']);
              await _localService.updateSyncStatus(localId, 1);
            }
          } catch (e) {
            debugPrint("Old gold purchase sync failed: $e");
          }
        }
      } else {
        await _remoteService.createPurchase(purchaseWithUserId.toJson());
      }

      await loadPurchases();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updatePurchase(OldGoldPurchaseModel purchase) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final updated = purchase.copyWith(userId: userId);
        await _localService.updatePurchase(updated);

        if (await _canSync()) {
          final freshPurchase = await _localService.getPurchaseById(
            purchase.id!,
          );
          if (freshPurchase?.serverId != null) {
            await _remoteService.updatePurchase(
              freshPurchase!.serverId!,
              freshPurchase.toJson(),
            );
            await _localService.updateSyncStatus(purchase.id!, 1);
          }
        }
      } else {
        await _remoteService.updatePurchase(
          (purchase.serverId ?? purchase.id)!,
          purchase.toJson(),
        );
      }

      await loadPurchases();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deletePurchase(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final purchase = await _localService.getPurchaseById(id);
        if (await _canSync() && purchase?.serverId != null) {
          await _remoteService.deletePurchase(purchase!.serverId!);
        }
        await _localService.deletePurchase(id);
      } else {
        await _remoteService.deletePurchase(id);
      }

      await loadPurchases();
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
      _filteredPurchases = _purchases;
    } else {
      _filteredPurchases = _purchases.where((purchase) {
        String customerName = "";
        try {
          final customer = customers.firstWhere(
            (c) => c.id == purchase.customerId,
          );
          customerName = customer.name.toLowerCase();
        } catch (_) {}

        final customerMatch = customerName.contains(_searchQuery);
        final amountMatch = (purchase.totalPaid ?? 0).toString().contains(
          _searchQuery,
        );

        return customerMatch || amountMatch;
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedPurchases() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedPurchases();

    for (final purchase in unsynced) {
      try {
        if (purchase.serverId == null) {
          final response = await _remoteService.createPurchase(
            purchase.toJson(),
          );
          final serverPurchase = response['purchase'];

          if (serverPurchase != null) {
            await _localService.updateServerId(
              purchase.id!,
              serverPurchase['id'],
            );
          }
        }

        await _localService.updateSyncStatus(purchase.id!, 1);
      } catch (e) {
        debugPrint("Old gold purchase sync failed: $e");
      }
    }

    await loadPurchases();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}
