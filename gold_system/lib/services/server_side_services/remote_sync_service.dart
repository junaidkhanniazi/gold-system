import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:assan_jewel/core/api_constants.dart';
import 'package:http/http.dart' as http;

class RemoteSyncService {
  // ================= FULL SYNC (Owner Only) =================
  static Future<Map<String, dynamic>> fullSync(String token) async {
    final response = await http.get(
      Uri.parse(ApiConstants.syncFull),
      headers: {'Authorization': 'Bearer $token'},
    );

    debugPrint("SYNC STATUS: ${response.statusCode}");
    debugPrint("SYNC BODY LENGTH: ${response.body.length}");

    if (response.statusCode == 200) {
      return safeJson(response.body);
    } else if (response.statusCode == 403) {
      throw Exception("SubUser not allowed to perform full sync");
    } else {
      throw Exception("Full sync failed");
    }
  }

  static Future<Map<String, dynamic>> incrementalSync(
    String token,
    String lastSync,
  ) async {
    final response = await http.get(
      Uri.parse("${ApiConstants.baseUrl}/sync/changes?lastSync=$lastSync"),
      headers: {"Authorization": "Bearer $token"},
    );

    debugPrint("SYNC STATUS: ${response.statusCode}");
    debugPrint("SYNC BODY LENGTH: ${response.body.length}");

    return safeJson(response.body);
  }
}
