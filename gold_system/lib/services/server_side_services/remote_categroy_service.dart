import 'dart:convert';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';

class RemoteCategoryService {
  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
  }

  /// CREATE CATEGORY
  Future<Map<String, dynamic>> createCategory(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createCategory),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// UPDATE CATEGORY
  Future<Map<String, dynamic>> updateCategory(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await http.put(
      Uri.parse("${ApiConstants.updateCategory}/$id"),
      headers: await _headers(),
      body: jsonEncode(data),
    );

    return safeJson(response.body);
  }

  /// DELETE CATEGORY
  Future<Map<String, dynamic>> deleteCategory(int id) async {
    final response = await http.delete(
      Uri.parse("${ApiConstants.deleteCategory}/$id"),
      headers: await _headers(),
    );

    return safeJson(response.body);
  }

  /// GET CATEGORIES
  Future<List<dynamic>> getCategories() async {
    final response = await http.get(
      Uri.parse(ApiConstants.categories),
      headers: await _headers(),
    );

    final body = safeJson(response.body);

    return body['categories'] ?? [];
  }

  Future<List<dynamic>> fetchCategoriesFromServer() async {
  final response = await http.get(
    Uri.parse(ApiConstants.categories),
    headers: await _headers(),
  );

  final body = safeJson(response.body);

  return body['categories'] ?? [];
}
}

