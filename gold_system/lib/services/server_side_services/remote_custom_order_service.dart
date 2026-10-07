import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';

class RemoteCustomOrderService {
  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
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

