import 'package:assan_jewel/core/report_export_service.dart';
import 'package:flutter/material.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/setting_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/local_settings_service.dart';
import '../services/server_side_services/remote_settings_service.dart';
import '../providers/subscription_provider.dart';
import '../core/network_helper.dart';
import '../services/receipt_pdf_service.dart';

class SettingsProvider extends ChangeNotifier {
  // Report PDFs are built without a BuildContext, so keep the shop name they
  // print in the header in step with every settings change.
  @override
  void notifyListeners() {
    ReportExportService.shopName = _settings?.shopName?.trim();
    super.notifyListeners();
  }

  late final SubscriptionProvider subscriptionProvider;

  SettingsProvider(this.subscriptionProvider);

  final LocalSettingsService _localService = LocalSettingsService();

  bool _isLoading = false;
  String? _errorMessage;
  SettingsModel? _settings;
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  /// Receipt paper size: `A4` / `80mm` / `58mm`.
  ///
  /// Deliberately device-local (SharedPreferences) rather than part of the
  /// synced settings row: the paper size belongs to the printer attached to
  /// *this* machine, so a counter with a thermal roll and a back office with
  /// an A4 printer can share one tenant without fighting over the value.
  static const String _receiptFormatKey = 'receipt.format';
  String _receiptFormat = 'A4';
  String get receiptFormat => _receiptFormat;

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
    await loadReceiptFormat();
  }

  /// Reads the stored paper size. Safe to call repeatedly.
  Future<void> loadReceiptFormat() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = ReceiptPdfService.normalizeFormat(
      prefs.getString(_receiptFormatKey),
    );
    if (stored != _receiptFormat) {
      _receiptFormat = stored;
      notifyListeners();
    }
  }

  /// Persists the paper size every receipt is rendered and printed at.
  Future<void> setReceiptFormat(String format) async {
    final normalized = ReceiptPdfService.normalizeFormat(format);
    if (normalized == _receiptFormat) return;
    _receiptFormat = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_receiptFormatKey, normalized);
  }

  /// LOAD SETTINGS
  Future<void> loadSettings() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    // Pulled in here as well as in [init] so any screen that loads
    // settings has the right paper size, even if it never called init.
    await loadReceiptFormat();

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
            final response =
                await RemoteSettingsService.saveSettings(localSettings);

            // The upsert echoes the stored row back under `data`.
            final saved = response['data'];
            if (localSettings.serverId == null && saved is Map) {
              final serverId = saved['id'];
              if (serverId is int) {
                await _localService.updateServerId(localId, serverId);
              }
            }

            if (response['success'] == true) {
              await _localService.updateSyncStatus(localId, 1);
            }
          }
        }
      } else {
        /// MOBILE — direct to server
        final response = await RemoteSettingsService.saveSettings(settings);
        if (response['success'] == false) {
          _errorMessage = response['message']?.toString() ??
              'Failed to save settings.';
          notifyListeners();
          return false;
        }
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
        final response = await RemoteSettingsService.saveSettings(setting);

        final saved = response['data'];
        if (setting.serverId == null && saved is Map && saved['id'] is int) {
          await _localService.updateServerId(setting.id!, saved['id'] as int);
        }

        if (response['success'] == true) {
          await _localService.updateSyncStatus(setting.id!, 1);
        }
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