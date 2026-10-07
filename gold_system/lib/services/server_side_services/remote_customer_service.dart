import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';

class RemoteCustomerService {
  /// 🔑 Common headers
  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
  }

  /// ================= CREATE CUSTOMER =================
  Future<Map<String, dynamic>> createCustomer(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.createCustomer),
        headers: await _headers(),
        body: jsonEncode(data),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      debugPrint(
        "Create customer failed: ${response.statusCode} - ${response.body}",
      );

      return {
        "success": false,
        "message": body['message'] ?? "Customer creation failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= UPDATE CUSTOMER =================
  Future<Map<String, dynamic>> updateCustomer(
    int id,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.put(
        Uri.parse("${ApiConstants.updateCustomer}/$id"),
        headers: await _headers(),
        body: jsonEncode(data),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      debugPrint(
        "Update customer failed: ${response.statusCode} - ${response.body}",
      );

      return {
        "success": false,
        "message": body['message'] ?? "Customer update failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= DELETE CUSTOMER =================
  Future<Map<String, dynamic>> deleteCustomer(int id) async {
    try {
      final response = await http.delete(
        Uri.parse("${ApiConstants.deleteCustomer}/$id"),
        headers: await _headers(),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      return {
        "success": false,
        "message": body['message'] ?? "Customer delete failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= GET ALL CUSTOMERS =================
  Future<List<dynamic>> getCustomers() async {
    try {
      final response = await http.get(
        Uri.parse(ApiConstants.customers),
        headers: await _headers(),
      );

      debugPrint("object");
      debugPrint(response.body);

      if (response.statusCode == 200) {
        final body = safeJson(response.body);

        return body['customers'] ?? [];
      }

      return [];
    } catch (e) {
      debugPrint("Get customers error: $e");

      return [];
    }
  }

  /// ================= GET CUSTOMER BY ID =================
  Future<Map<String, dynamic>?> getCustomerById(int id) async {
    try {
      final response = await http.get(
        Uri.parse("${ApiConstants.customers}/$id"),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);

        return body['customer'];
      }

      return null;
    } catch (e) {
      debugPrint("Get customer error: $e");

      return null;
    }
  }
}

