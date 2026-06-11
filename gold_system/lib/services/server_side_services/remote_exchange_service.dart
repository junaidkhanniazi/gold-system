import 'dart:convert';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:assan_jewel/core/api_constants.dart';

class RemoteExchangeService {
  /// ==============================
  /// AUTH HEADERS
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
  /// CREATE EXCHANGE
  /// ==============================
  Future<Map<String, dynamic>> createExchange(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createExchange),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception("Failed to create exchange");
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// UPDATE EXCHANGE
  /// ==============================
  Future<Map<String, dynamic>> updateExchange(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateExchange}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to update exchange");
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// GET ALL EXCHANGES
  /// ==============================
  Future<List<dynamic>> getExchanges() async {
    final response = await http.get(
      Uri.parse(ApiConstants.exchanges),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to fetch exchanges");
    }

    final data = safeJson(response.body);

    return data['exchanges'];
  }

  /// ==============================
  /// GET SINGLE EXCHANGE
  /// ==============================
  Future<Map<String, dynamic>> getExchange(int id) async {
    final response = await http.get(
      Uri.parse("${ApiConstants.exchanges}/$id"),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to fetch exchange");
    }

    return safeJson(response.body);
  }

  /// ==============================
  /// DELETE EXCHANGE
  /// ==============================
  Future<void> deleteExchange(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteExchange}/$id"),
      headers: await _headers(),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to delete exchange");
    }
  }
}
