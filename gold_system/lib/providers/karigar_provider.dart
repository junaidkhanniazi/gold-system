import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_karigar_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_karigar_service.dart';
import '../models/karigar_model.dart';

class KarigarProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  KarigarProvider(this.subscriptionProvider);

  final LocalKarigarService _localService = LocalKarigarService();
  final RemoteKarigarService _remoteService = RemoteKarigarService();

  bool _isLoading = false;
  String? _errorMessage;
  List<KarigarModel> _karigars = [];
  List<KarigarModel> _filteredKarigars = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<KarigarModel> get karigars => _karigars;
  List<KarigarModel> get filteredKarigars => _filteredKarigars;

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
  Future<void> loadKarigars() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _karigars = await _localService.getKarigars();
      } else {
        final result = await _remoteService.getKarigars();
        _karigars = result.map((e) => KarigarModel.fromJson(e)).toList();
      }
      _filteredKarigars = _karigars;
    } catch (e) {
      _errorMessage = "Failed to load karigars: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addKarigar(KarigarModel karigar) async {
    try {
      final userId = await _getUserId();
      final karigarWithUserId = karigar.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createKarigar(karigarWithUserId);

        if (await _canSync()) {
          final response = await _remoteService.createKarigar(
            karigarWithUserId.toJson(),
          );
          final serverKarigar = response['karigar'];

          if (serverKarigar != null) {
            await _localService.updateServerId(insertedId, serverKarigar['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createKarigar(karigarWithUserId.toJson());
      }

      await loadKarigars();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateKarigar(KarigarModel karigar) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getKarigarById(
          karigar.id!,
          
        );
        final updated = karigar.copyWith(
          createdOn: existing?.createdOn,
          userId: userId,
        );
        await _localService.updateKarigar(updated);

        if (await _canSync()) {
          final fresh = await _localService.getKarigarById(karigar.id!);
          if (fresh?.serverId != null) {
            await _remoteService.updateKarigar(
              fresh!.serverId!,
              fresh.toJson(),
            );
            await _localService.updateSyncStatus(karigar.id!, 1);
          }
        }
      } else {
        await _remoteService.updateKarigar((karigar.serverId ?? karigar.id)!, karigar.toJson());
      }

      await loadKarigars();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteKarigar(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final karigar = await _localService.getKarigarById(id);
        if (await _canSync() && karigar?.serverId != null) {
          await _remoteService.deleteKarigar(karigar!.serverId!);
        }
        await _localService.deleteKarigar(id);
      } else {
        await _remoteService.deleteKarigar(id);
      }

      await loadKarigars();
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
      _filteredKarigars = _karigars;
    } else {
      _filteredKarigars = _karigars.where((karigar) {
        return karigar.name!.toLowerCase().contains(query.toLowerCase());
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedKarigars() async {
    debugPrint("🚀 START: syncUnsyncedKarigars");

    if (!PlatformHelper.isDesktop) {
      debugPrint("⚠️ Skipped: Not desktop");
      return;
    }

    final canSync = await _canSync();
    debugPrint("🌐 Can Sync: $canSync");

    if (!canSync) {
      debugPrint("❌ Sync blocked (offline / no token / no subscription)");
      return;
    }

    final userId = await _getUserId();
    debugPrint("👤 User ID: $userId");

    final unsynced = await _localService.getUnsyncedKarigars();
    debugPrint("📦 Unsynced karigars count: ${unsynced.length}");

    if (unsynced.isEmpty) {
      debugPrint("✅ No karigars to sync");
      return;
    }

    for (final localKarigar in unsynced) {
      debugPrint("🔄 Processing Local Karigar ID: ${localKarigar.id}");

      final karigar = await _localService.getKarigarById(
        localKarigar.id!,
      );

      if (karigar == null) {
        debugPrint("⚠️ Karigar not found locally, skipping...");
        continue;
      }

      debugPrint("👤 Karigar Data:");
      debugPrint("   Name: ${karigar.name}");
      debugPrint("   Phone: ${karigar.phone}");
      debugPrint("   Server ID: ${karigar.serverId}");

      try {
        if (karigar.serverId == null) {
          debugPrint("🆕 Creating karigar on server...");

          final response = await _remoteService.createKarigar(karigar.toJson());

          debugPrint("📥 Create Response: $response");

          final serverKarigar = response['karigar'];

          if (serverKarigar != null) {
            debugPrint("✅ Server ID received: ${serverKarigar['id']}");

            await _localService.updateServerId(
              karigar.id!,
              serverKarigar['id'],
            );

            debugPrint("🔗 Local serverId updated");
          } else {
            debugPrint("⚠️ No server karigar returned");
          }
        } else {
          debugPrint("✏️ Updating karigar on server ID: ${karigar.serverId}");

          final response = await _remoteService.updateKarigar(
            (karigar.serverId ?? karigar.id)!,
            karigar.toJson(),
          );

          debugPrint("📥 Update Response: $response");
        }

        await _localService.updateSyncStatus(karigar.id!, 1);
        debugPrint("✅ Sync status updated (DONE)");
      } catch (e) {
        debugPrint("❌ ERROR syncing karigar ID ${karigar.id}: $e");
      }
    }

    debugPrint("🔄 Reloading karigars from local DB...");
    await loadKarigars();

    debugPrint("🏁 END: syncUnsyncedKarigars");
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }

  KarigarModel? findById(int? id) {
    try {
      return karigars.firstWhere((k) => k.id == id);
    } catch (_) {
      return null;
    }
  }
}
