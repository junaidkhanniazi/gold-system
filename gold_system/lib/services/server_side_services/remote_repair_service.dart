import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';

class RemoteRepairService {
  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
  }

  /// CREATE REPAIR
  Future<Map<String, dynamic>> createRepair(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createRepair),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// UPDATE REPAIR
  Future<Map<String, dynamic>> updateRepair(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateRepair}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// DELETE REPAIR
  Future<Map<String, dynamic>> deleteRepair(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteRepair}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// GET REPAIRS
  Future<List<dynamic>> getRepairs() async {
    final response = await http.get(
      Uri.parse(ApiConstants.repairs),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    debugPrint(body.toString());

    return body['repairs'] ?? [];
  }
}

