import 'dart:convert';

import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class RemoteCustomerLedgerEntryService {
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<Map<String, String>> _headers() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> createEntry(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse(ApiConstants.createCustomerLedgerEntry),
      headers: await _headers(),
      body: jsonEncode(data),
    );
    return safeJson(response.body);
  }

  Future<Map<String, dynamic>> deleteEntry(int id) async {
    final response = await http.delete(
      Uri.parse('${ApiConstants.deleteCustomerLedgerEntry}/$id'),
      headers: await _headers(),
    );
    return safeJson(response.body);
  }

  Future<List<dynamic>> getEntries({int? customerId}) async {
    final uri = customerId == null
        ? Uri.parse(ApiConstants.customerLedgerEntries)
        : Uri.parse('${ApiConstants.customerLedgerEntries}?customerId=$customerId');
    final response = await http.get(uri, headers: await _headers());
    final body = safeJson(response.body);
    return body['entries'] ?? [];
  }
}
