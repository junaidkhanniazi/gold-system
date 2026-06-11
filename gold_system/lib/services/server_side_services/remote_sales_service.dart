import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/api_constants.dart';

class RemoteSalesService {
  /// GET AUTH TOKEN
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("auth_token");
  }

  /// HEADERS
  Future<Map<String, String>> _headers() async {
    final token = await _getToken();

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  // /// ==============================
  // /// CREATE SALE (POS)
  // /// ==============================
  // Future<Map<String,dynamic>> createSale(
  //     Map<String,dynamic> data
  // ) async {

  //   final response = await http.post(
  //     Uri.parse(ApiConstants.createSale),
  //     headers: await _headers(),
  //     body: jsonEncode(data),
  //   );

  //   return safeJson(response.body);
  // }

  /// ==============================
  /// CREATE SALE (API)
  /// ==============================
  Future<Map<String, dynamic>> createSale(Map<String, dynamic> data) async {
    debugPrint("=====================================");
    debugPrint("🌐 API CALL → CREATE SALE");
    debugPrint("URL: ${ApiConstants.createSale}");
    debugPrint("Payload:");
    debugPrint('$data');
    debugPrint("=====================================");

    final response = await http.post(
      Uri.parse(ApiConstants.createSale),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    debugPrint("📥 Server Status: ${response.statusCode}");
    debugPrint("📥 Server Body:");
    debugPrint(response.body);

    return safeJson(response.body);
  }

  /// ==============================
  /// UPDATE SALE
  /// ==============================
  Future<Map<String, dynamic>> updateSale(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateSale}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// ==============================
  /// DELETE SALE
  /// ==============================
  Future<Map<String, dynamic>> deleteSale(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteSale}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// ==============================
  /// GET SALES
  /// ==============================
  Future<List<dynamic>> getSales() async {
    final response = await http.get(
      Uri.parse(ApiConstants.sales),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    return body['sales'] ?? [];
  }

  /// ==============================
  /// GET SALE DETAILS
  /// ==============================
  Future<Map<String, dynamic>> getSaleDetails(int id) async {
    final response = await http.get(
      Uri.parse("${ApiConstants.saleDetails}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }
}
