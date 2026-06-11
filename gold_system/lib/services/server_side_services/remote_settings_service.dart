import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:flutter/services.dart';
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

  /// ================= SAVE SETTINGS (CREATE / UPDATE) =================
  /// If `serverId` is provided, it performs a PUT (update), otherwise POST (create)
  static Future<Map<String, dynamic>> saveSettings({
    int? serverId,
    required String shopName,
    required String shopPhone,
    required String shopAddress,
    required String currency,
  }) async {
    try {
      final url = serverId != null
          ? "${ApiConstants.settings}/$serverId" // Update existing
          : ApiConstants.settings; // Create new

      final response = await (serverId != null
          ? http.put(
              Uri.parse(url),
              headers: await _headers(),
              body: jsonEncode({
                "shopName": shopName,
                "shopPhone": shopPhone,
                "shopAddress": shopAddress,
                "currency": currency,
              }),
            )
          : http.post(
              Uri.parse(url),
              headers: await _headers(),
              body: jsonEncode({
                "shopName": shopName,
                "shopPhone": shopPhone,
                "shopAddress": shopAddress,
                "currency": currency,
              }),
            ));

      debugPrint("Settings Response: ${response.statusCode} - ${response.body}");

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
