import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';

class RemoteKarigarService {
  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
  }

  /// CREATE KARIGAR
  Future<Map<String, dynamic>> createKarigar(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createKarigar),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    debugPrint(response.body);
    debugPrint("object");

    return safeJson(response.body);
  }

  /// UPDATE KARIGAR
  Future<Map<String, dynamic>> updateKarigar(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateKarigar}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// DELETE KARIGAR
  Future<Map<String, dynamic>> deleteKarigar(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteKarigar}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// GET KARIGARS
  Future<List<dynamic>> getKarigars() async {
    final response = await http.get(
      Uri.parse(ApiConstants.karigars),
      headers: await _headers(),
    );

    final body = safeJson(response.body);


    debugPrint(response.body);

    return body['karigars'] ?? [];
  }
}

