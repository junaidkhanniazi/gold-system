import 'package:assan_jewel/services/server_side_services/remote_settings_service.dart';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/services/local_settings_service.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InvoiceHelper {
  static Future<String> generateInvoiceNumber() async {
    String prefix = 'INV';

    try {
      String? shopName = await _getShopName();

      if (shopName != null && shopName.isNotEmpty) {
        String cleanName = shopName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
        if (cleanName.length >= 3) {
          prefix = cleanName.substring(0, 3).toUpperCase();
        } else if (cleanName.isNotEmpty) {
          prefix = cleanName.toUpperCase().padRight(3, 'X');
        }
      }
    } catch (e) {
      debugPrint('Error getting shop name for invoice: $e');
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final randomPart = timestamp.substring(timestamp.length - 6);

    return '$prefix$randomPart';
  }

  static Future<String?> _getShopName() async {
    if (PlatformHelper.isDesktop) {
      final localService = LocalSettingsService();
      await localService.init();
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt("user_id") ?? 0;
      final settings = await localService.getSettings();
      return settings?.shopName;
    } else {
      final remoteSettings = await RemoteSettingsService.getSettings();
      return remoteSettings?['shopName'];
    }
  }
}
