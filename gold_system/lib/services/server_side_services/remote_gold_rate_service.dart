import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/api_constants.dart';

class RemoteGoldRateService {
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

  /// CREATE
  Future<Map<String, dynamic>> createRate(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createGoldRate),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// UPDATE
  Future<Map<String, dynamic>> updateRate(
    int id,
    Map<String, dynamic> data,
  ) async {

    debugPrint("object77");
    final response = await http.put(
      Uri.parse("${ApiConstants.updateGoldRate}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    debugPrint("Response Status: ${response.statusCode}, Body: ${response.body}");

    return safeJson(response.body);
  }

  /// GET ALL
  Future<List<dynamic>> getRates() async {
    final response = await http.get(
      Uri.parse(ApiConstants.goldRates),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    debugPrint(body.toString());

    return body['rates'] ?? [];
  }
}
