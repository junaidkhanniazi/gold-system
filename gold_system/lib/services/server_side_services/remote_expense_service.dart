import 'dart:convert';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/api_constants.dart';

class RemoteExpenseService {
  /// GET TOKEN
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

  /// CREATE EXPENSE
  Future<Map<String, dynamic>> createExpense(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createExpense),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// UPDATE EXPENSE
  Future<Map<String, dynamic>> updateExpense(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateExpense}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// DELETE EXPENSE
  Future<Map<String, dynamic>> deleteExpense(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteExpense}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// GET EXPENSES
  Future<List<dynamic>> getExpenses() async {
    final response = await http.get(
      Uri.parse(ApiConstants.expenses),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    return body['expenses'] ?? [];
  }
}
