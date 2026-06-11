import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_gold_rate_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_gold_rate_service.dart';
import '../models/gold_rate_model.dart';

class GoldRateProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  GoldRateProvider(this.subscriptionProvider);

  final LocalGoldRateService _localService = LocalGoldRateService();
  final RemoteGoldRateService _remoteService = RemoteGoldRateService();

  bool _isLoading = false;
  String? _errorMessage;
  List<GoldRateModel> _rates = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<GoldRateModel> get rates => _rates;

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
  Future<void> loadRates() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _rates = await _localService.getRates();
      } else {
        // final result = await _remoteService.getRates();
        // _rates = result.map((e) => GoldRateModel.fromJson(e)).toList();

        final result = await _remoteService.getRates();

        _rates = result.map((e) => GoldRateModel.fromJson(e)).toList();
      }
    } catch (e) {
      _errorMessage = "Failed to load rates: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addRate(GoldRateModel rate) async {
    try {
      final userId = await _getUserId();
      final rateWithUserId = rate.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createRate(rateWithUserId);

        if (await _canSync()) {
          final response = await _remoteService.createRate(
            rateWithUserId.toJson(),
          );
          final serverRate = response['rate'];

          if (serverRate != null) {
            await _localService.updateServerId(insertedId, serverRate['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createRate(rateWithUserId.toJson());
      }

      await loadRates();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateRate(GoldRateModel rate) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final updatedRate = rate.copyWith(userId: userId);
        await _localService.updateRate(updatedRate);

        if (await _canSync()) {
          if (rate.serverId != null) {
            await _remoteService.updateRate(
              (rate.serverId ?? rate.id)!,
              updatedRate.toJson(),
            );
            await _localService.updateSyncStatus(rate.id!, 1);
          }
        }
      } else {
        debugPrint("object3 ");
        // await _remoteService.updateRate((rate.serverId ?? rate.id)!, rate.toJson());
        await _remoteService.updateRate(rate.id!, rate.toJson());
      }

      await loadRates();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedRates() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    debugPrint("🔄 Syncing unsynced gold rates...");

    final unsynced = await _localService.getUnsyncedRates();

    for (final localRate in unsynced) {
      final rate = await _localService.getRateById(localRate.id!);
      if (rate == null) continue;

      debugPrint("🔄 Syncing rate: ${rate.id}");

      try {
        if (rate.serverId == null) {
          final response = await _remoteService.createRate(rate.toJson());
          final serverRate = response['rate'];

          if (serverRate != null) {
            await _localService.updateServerId(rate.id!, serverRate['id']);
          }
        } else {
          await _remoteService.updateRate((rate.serverId ?? rate.id)!, rate.toJson());
        }

        await _localService.updateSyncStatus(rate.id!, 1);
      } catch (e) {
        debugPrint("❌ Gold Rate sync failed: $e");
      }
    }

    await loadRates();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}
