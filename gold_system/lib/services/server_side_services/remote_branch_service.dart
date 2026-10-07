import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';
import 'package:assan_jewel/models/branch_model.dart';

class RemoteBranchService {
  Future<Map<String, dynamic>> list() async {
    final res = await http.get(
      Uri.parse(ApiConstants.branches),
      headers: await AuthHeaders.json(),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw Exception(body['error'] ?? 'Failed to load branches');
    }
    return body;
  }

  Future<Branch> create(Branch branch) async {
    final res = await http.post(
      Uri.parse(ApiConstants.branches),
      headers: await AuthHeaders.json(),
      body: jsonEncode(branch.toJson()),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw Exception(body['error'] ?? 'Failed to create branch');
    }
    return Branch.fromJson(Map<String, dynamic>.from(body['data'] as Map));
  }

  Future<Branch> update(int id, Branch branch) async {
    final res = await http.put(
      Uri.parse('${ApiConstants.branches}/$id'),
      headers: await AuthHeaders.json(),
      body: jsonEncode(branch.toJson()),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw Exception(body['error'] ?? 'Failed to update branch');
    }
    return Branch.fromJson(Map<String, dynamic>.from(body['data'] as Map));
  }

  Future<void> setDefault(int id) async {
    final res = await http.post(
      Uri.parse('${ApiConstants.branches}/$id/set-default'),
      headers: await AuthHeaders.json(),
    );
    if (res.statusCode >= 400) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception(body['error'] ?? 'Failed to set default branch');
    }
  }

  Future<void> delete(int id) async {
    final res = await http.delete(
      Uri.parse('${ApiConstants.branches}/$id'),
      headers: await AuthHeaders.json(),
    );
    if (res.statusCode >= 400) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception(body['error'] ?? 'Failed to delete branch');
    }
  }

  /// Branch slots the owner has requested, plus the current entitlement.
  Future<Map<String, dynamic>> listPurchases() async {
    final res = await http.get(
      Uri.parse('${ApiConstants.branches}/purchases'),
      headers: await AuthHeaders.json(),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw Exception(body['error'] ?? 'Failed to load branch purchases');
    }
    return body;
  }

  /// Buy one more branch slot. The proof image is required by the backend's
  /// image filter, so send the real MIME type rather than octet-stream.
  Future<Map<String, dynamic>> requestPurchase({
    required File paymentProof,
    String? branchName,
  }) async {
    final headers = await AuthHeaders.json();
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConstants.branches}/purchase'),
    );
    req.headers['Authorization'] = headers['Authorization'] ?? '';
    if (headers['X-Branch-Id'] != null) {
      req.headers['X-Branch-Id'] = headers['X-Branch-Id']!;
    }
    if (branchName != null && branchName.trim().isNotEmpty) {
      req.fields['branchName'] = branchName.trim();
    }
    req.files.add(
      await http.MultipartFile.fromPath(
        'paymentProof',
        paymentProof.path,
        contentType: _imageMediaType(paymentProof.path),
      ),
    );

    final streamed = await req.send();
    final body = jsonDecode(await streamed.stream.bytesToString())
        as Map<String, dynamic>;
    if (streamed.statusCode >= 400) {
      throw Exception(body['error'] ?? 'Failed to submit branch purchase');
    }
    return body;
  }

  static MediaType _imageMediaType(String path) {
    switch (path.toLowerCase().split('.').last) {
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      default:
        return MediaType('image', 'jpeg');
    }
  }
}
