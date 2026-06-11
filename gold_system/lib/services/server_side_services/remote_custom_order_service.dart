import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/api_constants.dart';

class RemoteCustomOrderService {
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("auth_token");
  }

  Future<Map<String, String>> _headers() async {
    final token = await _getToken();

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  /// CREATE ORDER
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createCustomOrder),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// UPDATE ORDER
  Future<Map<String, dynamic>> updateOrder(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateCustomOrder}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// DELETE ORDER
  Future<Map<String, dynamic>> deleteOrder(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteCustomOrder}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// GET ORDERS
  Future<List<dynamic>> getOrders() async {
    final response = await http.get(
      Uri.parse(ApiConstants.customOrders),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    debugPrint(response.body);

    return body['orders'] ?? [];
  }
}
