import 'package:assan_jewel/services/customer_local_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_repair_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_repair_service.dart';
import '../models/repair_model.dart';

class RepairProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  RepairProvider(this.subscriptionProvider);

  final LocalRepairService _localService = LocalRepairService();
  final RemoteRepairService _remoteService = RemoteRepairService();
  final LocalCustomerService _localCustomerService = LocalCustomerService();

  bool _isLoading = false;
  String? _errorMessage;
  List<RepairModel> _repairs = [];
  List<RepairModel> _filteredRepairs = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<RepairModel> get repairs => _repairs;
  List<RepairModel> get filteredRepairs => _filteredRepairs;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// LOAD
  Future<void> loadRepairs() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        debugPrint("💻 Loading repairs from LOCAL DB...");
        _repairs = await _localService.getRepairs();
      } else {
        debugPrint("🌐 Loading repairs from API...");

        final List result = await _remoteService.getRepairs();

        debugPrint("📦 RAW REPAIR LIST: $result");
        debugPrint("📊 Length: ${result.length}");

        _repairs = result
            .map((e) {
              try {
                debugPrint("🔍 Parsing repair: $e");
                return RepairModel.fromJson(e);
              } catch (err) {
                debugPrint("❌ Repair parse error: $err");
                return null;
              }
            })
            .whereType<RepairModel>()
            .toList();
      }

      _filteredRepairs = _repairs;

      debugPrint("✅ FINAL Repairs Loaded: ${_repairs.length}");
    } catch (e, stack) {
      debugPrint("❌ LOAD REPAIRS ERROR: $e");
      debugPrint('$stack');
      _errorMessage = "Failed to load repairs: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addRepair(RepairModel repair) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        /// 🔥 STEP 1: LOCAL CUSTOMER FETCH
        final localCustomer = await _localCustomerService.getCustomerById(
          repair.customerId!,
        );

        if (localCustomer == null) {
          throw Exception("Customer not found");
        }

        /// 🔥 STEP 2: CHECK SERVER ID
        if (localCustomer.serverId == null) {
          throw Exception("Customer not synced yet");
        }

        /// 🔥 STEP 3: LOCAL SAVE (local id ke sath)
        final localRepair = repair.copyWith(
          userId: userId,
          customerId: repair.customerId,
        );

        final insertedId = await _localService.createRepair(localRepair);

        /// 🔥 SERVER SAVE (server id ke sath)
        if (await _canSync()) {
          final serverRepairPayload = repair.copyWith(
            userId: userId,
            customerId: localCustomer.serverId,
          );

          final response = await _remoteService.createRepair(
            serverRepairPayload.toJson(),
          );

          final serverRepair = response['repair'];

          if (serverRepair != null) {
            await _localService.updateServerId(insertedId, serverRepair['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        /// MOBILE
        final repairWithUserId = repair.copyWith(userId: userId);
        await _remoteService.createRepair(repairWithUserId.toJson());
      }

      await loadRepairs();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateRepair(RepairModel repair) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        /// 🔥 STEP 1: GET EXISTING
        final existing = await _localService.getRepairById(repair.id!);

        /// 🔥 STEP 2: UPDATE LOCAL
        final updatedLocal = repair.copyWith(
          createdOn: existing?.createdOn,
          userId: userId,
          customerId: repair.customerId,
        );

        await _localService.updateRepair(updatedLocal);

        /// 🔥 STEP 3: MAP CUSTOMER → SERVER ID
        final localCustomer = await _localCustomerService.getCustomerById(
          repair.customerId!,
        );

        if (localCustomer?.serverId == null) {
          throw Exception("Customer not synced yet");
        }

        /// 🔥 STEP 4: SEND TO SERVER
        if (await _canSync()) {
          final serverPayload = updatedLocal.copyWith(
            customerId: localCustomer!.serverId,
          );

          final fresh = await _localService.getRepairById(repair.id!);

          if (fresh?.serverId != null) {
            await _remoteService.updateRepair(
              fresh!.serverId!,
              serverPayload.toJson(),
            );

            await _localService.updateSyncStatus(repair.id!, 1);
          }
        }
      } else {
        /// MOBILE
        await _remoteService.updateRepair((repair.serverId ?? repair.id)!, repair.toJson());
      }

      await loadRepairs();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteRepair(int id) async {
    try {
      if (PlatformHelper.isDesktop) {
        final repair = await _localService.getRepairById(id);
        if (await _canSync() && repair?.serverId != null) {
          await _remoteService.deleteRepair(repair!.serverId!);
        }
        await _localService.deleteRepair(id);
      } else {
        await _remoteService.deleteRepair(id);
      }

      await loadRepairs();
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
      _filteredRepairs = _repairs;
    } else {
      _filteredRepairs = _repairs.where((repair) {
        return (repair.itemDescription ?? "").toLowerCase().contains(
          query.toLowerCase(),
        );
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedRepairs() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final unsynced = await _localService.getUnsyncedRepairs();

    for (final localRepair in unsynced) {
      final repair = await _localService.getRepairById(localRepair.id!);
      if (repair == null) continue;

      try {
        if (repair.serverId == null) {
          final response = await _remoteService.createRepair(repair.toJson());
          final serverRepair = response['repair'];

          if (serverRepair != null) {
            await _localService.updateServerId(repair.id!, serverRepair['id']);
          }
        } else {
          await _remoteService.updateRepair((repair.serverId ?? repair.id)!, repair.toJson());
        }

        await _localService.updateSyncStatus(repair.id!, 1);
      } catch (e) {
        debugPrint("❌ Repair sync failed: $e");
      }
    }

    await loadRepairs();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }

  RepairModel? findById(int? id) {
    try {
      return repairs.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }
}
