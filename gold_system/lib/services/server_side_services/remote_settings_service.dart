import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:assan_jewel/models/setting_model.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api_constants.dart';

class RemoteSettingsService {
  /// 🔑 Get Token
  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("auth_token");
  }

  /// 🔑 Headers
  static Future<Map<String, String>> _headers() async {
    final token = await _getToken();
    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  /// ================= GET SETTINGS =================
  static Future<Map<String, dynamic>?> getSettings() async {
    try {
      final headers = await _headers();

      final response = await http.get(
        Uri.parse(ApiConstants.settings),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);
        return body["data"];
      }

      return null;
    } catch (e) {
      debugPrint("❌ ERROR BEFORE REQUEST: $e");
      return null;
    }
  }

  /// ================= SAVE SETTINGS (UPSERT) =================
  ///
  /// Always POSTs. The backend upserts on `ownerId` (`ON DUPLICATE KEY
  /// UPDATE`), and there is no `PUT /settings/:id` route — the previous
  /// version issued one whenever a `serverId` was known, which 404'd. On
  /// mobile (settings are remote-only) that meant the receipt header,
  /// footer, terms, tax and logo toggle silently never saved, which is
  /// why receipt settings did not show up on the printed receipt.
  ///
  /// All receipt fields are sent too; the old call shipped only the four
  /// shop-identity fields, so even a successful save dropped them.
  static Future<Map<String, dynamic>> saveSettings(
    SettingsModel settings,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.settings),
        headers: await _headers(),
        body: jsonEncode({
          'shopName': settings.shopName,
          'shopPhone': settings.shopPhone,
          'shopAddress': settings.shopAddress,
          'currency': settings.currency,
          'receiptHeader': settings.receiptHeader,
          'receiptFooter': settings.receiptFooter,
          'receiptTerms': settings.receiptTerms,
          'taxRate': settings.taxRate,
          'taxLabel': settings.taxLabel,
          'showShopLogo': settings.showShopLogo ? 1 : 0,
        }),
      );

      debugPrint(
        "Settings Response: ${response.statusCode} - ${response.body}",
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Settings save failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }
}
