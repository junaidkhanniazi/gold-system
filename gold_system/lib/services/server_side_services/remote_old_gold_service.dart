import 'dart:convert';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:assan_jewel/core/api_constants.dart';

class RemoteOldGoldService {
  /// ==============================
  /// GET AUTH HEADERS
  /// ==============================
  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  /// ==============================
  /// CREATE PURCHASE
  /// ==============================
  Future<Map<String, dynamic>> createPurchase(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createOldGoldPurchase),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      final body = safeJson(response.body);
      final msg = body is Map
          ? (body['message'] ?? body['error'] ?? response.body)
          : response.body;
      throw Exception(
        'Failed to create old gold purchase (${response.statusCode}): $msg',
      );
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// GET PURCHASES
  /// ==============================
  Future<List<dynamic>> getPurchases() async {
    final response = await http.get(
      Uri.parse(ApiConstants.oldGoldPurchases),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to fetch purchases");
    }

    final data = safeJson(response.body);

    return data['purchases'];
  }

  /// ==============================
  /// GET SINGLE PURCHASE
  /// ==============================
  Future<Map<String, dynamic>> getPurchase(int id) async {
    final response = await http.get(
      Uri.parse("${ApiConstants.oldGoldPurchases}/$id"),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to fetch purchase");
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// UPDATE PURCHASE
  /// ==============================
  Future<Map<String, dynamic>> updatePurchase(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateOldGoldPurchase}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to update purchase");
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// DELETE PURCHASE
  /// ==============================
  Future<void> deletePurchase(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteOldGoldPurchase}/$id"),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to delete purchase");
    }
  }
}
