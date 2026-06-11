import 'package:flutter/material.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/setting_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/local_settings_service.dart';
import '../services/server_side_services/remote_settings_service.dart';
import '../providers/subscription_provider.dart';
import '../core/network_helper.dart';

class SettingsProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;

  SettingsProvider(this.subscriptionProvider);

  final LocalSettingsService _localService = LocalSettingsService();

  bool _isLoading = false;
  String? _errorMessage;
  SettingsModel? _settings;
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SettingsModel? get settings => _settings;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// SHOP SETUP CHECK
  bool get isShopSetupComplete {
    if (!_isInitialized || _isLoading) return true;

    if (!PlatformHelper.isDesktop) {
      if (_settings == null) return true;
    }

    if (_settings == null) return false;

    return (_settings?.shopName?.trim().isNotEmpty ?? false) &&
        (_settings?.shopPhone?.trim().isNotEmpty ?? false) &&
        (_settings?.shopAddress?.trim().isNotEmpty ?? false) &&
        (_settings?.currency?.trim().isNotEmpty ?? false);
  }

  String get setupMessage {
    if (isShopSetupComplete) return '';
    final missing = <String>[];
    if ((_settings?.shopName?.trim().isEmpty ?? true)) {
      missing.add('دکان کا نام');
    }
    if ((_settings?.shopPhone?.trim().isEmpty ?? true)) missing.add('فون');
    if ((_settings?.shopAddress?.trim().isEmpty ?? true)) missing.add('پتہ');
    if ((_settings?.currency?.trim().isEmpty ?? true)) missing.add('کرنسی');
    return missing.join(', ');
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _localService.init();
    }
  }

  /// LOAD SETTINGS
  Future<void> loadSettings() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        /// DESKTOP — local first, then remote if empty
        _settings = await _localService.getSettings();

        if (_settings == null && await NetworkHelper.isConnected()) {
          final remote = await RemoteSettingsService.getSettings();
          if (remote != null) {
            final model = SettingsModel.fromJson({
              ...remote,
              'userId': userId,
            });
            final id = await _localService.createSettings(model);
            _settings = model.copyWith(id: id, isSynced: 1);
          }
        }
      } else {

        /// MOBILE — remote only
        final remote = await RemoteSettingsService.getSettings();
        if (remote != null) {
          _settings = SettingsModel.fromJson(remote);
        }
      }
    } catch (e) {
      _errorMessage = "Failed to load settings: $e";
    }

    _isLoading = false;
    _isInitialized = true;
    notifyListeners();
  }

  /// SAVE SETTINGS
  Future<bool> saveSettings(SettingsModel settings) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();
      final settingsWithUserId = settings.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        /// DESKTOP — save local, then sync if possible
        final existing = await _localService.getSettings();
        int localId;

        if (existing == null) {
          localId = await _localService.createSettings(settingsWithUserId);
        } else {
          final updated = settingsWithUserId.copyWith(
            id: existing.id,
            serverId: existing.serverId,
            createdOn: existing.createdOn,
            isSynced: 0,
          );
          await _localService.updateSettings(updated);
          localId = existing.id!;
        }

        if (await _canSync()) {
          final localSettings = await _localService.getSettings();
          if (localSettings != null) {
            final response = await RemoteSettingsService.saveSettings(
              serverId: localSettings.serverId,
              shopName: localSettings.shopName!,
              shopPhone: localSettings.shopPhone!,
              shopAddress: localSettings.shopAddress!,
              currency: localSettings.currency!,
            );

            if (localSettings.serverId == null && response['id'] != null) {
              await _localService.updateServerId(localId, response['id']);
            }

            await _localService.updateSyncStatus(localId, 1);
          }
        }
      } else {
        /// MOBILE — direct to server
        await RemoteSettingsService.saveSettings(
          serverId: settings.serverId,
          shopName: settings.shopName!,
          shopPhone: settings.shopPhone!,
          shopAddress: settings.shopAddress!,
          currency: settings.currency!,
        );
      }

      await loadSettings();
      return true;
    } catch (e) {
      _errorMessage = "Failed to save settings: $e";
      notifyListeners();
      return false;
    }
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedSettings() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsynced();

    for (final setting in unsynced) {
      try {
        final response = await RemoteSettingsService.saveSettings(
          serverId: setting.serverId,
          shopName: setting.shopName!,
          shopPhone: setting.shopPhone!,
          shopAddress: setting.shopAddress!,
          currency: setting.currency!,
        );

        if (setting.serverId == null && response['id'] != null) {
          await _localService.updateServerId(setting.id!, response['id']);
        }

        await _localService.updateSyncStatus(setting.id!, 1);
      } catch (e) {
        debugPrint("❌ Settings sync failed: $e");
      }
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final token = await getToken();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && token != null && hasBackup;
  }
}