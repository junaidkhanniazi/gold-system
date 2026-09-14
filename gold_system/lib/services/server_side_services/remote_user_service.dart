import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api_constants.dart';

class RemoteUserService {
  /// 🔑 Get token from SharedPreferences
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("auth_token");
  }

  /// 🔑 Headers with token
  Future<Map<String, String>> _headers() async {
    final token = await _getToken();

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  // ================= REGISTER =================
  /// Signup also carries the shop identity — [shopName], [whatsapp] and
  /// [shopAddress] — which the server writes into the tenant's settings row,
  /// so shop info and receipts are pre-filled on first sign-in.
  Future<Map<String, dynamic>> registerToServer({
    required String name,
    required String email,
    required String password,
    required String username,
    required String role,
    required String shopName,
    required String whatsapp,
    required String shopAddress,
    int? parentId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.register),
        headers: await _headers(),
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'username': username,
          'role': role,
          'shopName': shopName,
          'whatsapp': whatsapp,
          'shopAddress': shopAddress,
          'parentId': parentId,
        }),
      );

      final body = safeJson(response.body);

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          body['success'] == true) {
        return {
          'success': true,
          'token': body['token'],
          'user': body['user'],
          'message': body['message'],
          'trialEndsAt': body['trialEndsAt'],
          'mustPurchase': body['mustPurchase'] == true,
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? body['error'] ?? 'Registration failed',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  // ================= LOGIN =================
  Future<Map<String, dynamic>> loginFromServer({
    required String login,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.login),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'login': login, 'password': password}),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        return {
          'success': true,
          'token': body['token'],
          'user': body['user'],
          'subscription': body['subscription'],
          'trialEndsAt': body['trialEndsAt'],
          'mustPurchase': body['mustPurchase'] == true,
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? body['error'] ?? 'Login failed',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  // ================= CREATE USER WITH PERMISSIONS =================
  Future<Map<String, dynamic>> createUserWithPermissions({
    required String name,
    required String email,
    required String password,
    required String username,
    required String role,
    required int parentId,
    required List<Map<String, dynamic>> permissions,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.createUser),
        headers: await _headers(),
        body: jsonEncode({
          "name": name,
          "email": email,
          "password": password,
          "username": username,
          "role": role,
          "parentId": parentId,
          "permissions": permissions,
        }),
      );

      debugPrint("📥 API Response (${response.statusCode}): ${response.body}");

      final body = safeJson(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      return {
        "success": false,
        "message": body['message'] ?? "User creation failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  // ================= UPDATE USER WITH PERMISSIONS =================
  Future<Map<String, dynamic>> updateUserWithPermissions({
    required int userId,
    required String name,
    required String username,
    required String role,
    required List<Map<String, dynamic>> permissions,
  }) async {
    try {
      final response = await http.put(
        Uri.parse("${ApiConstants.updateUser}/$userId"),
        headers: await _headers(),
        body: jsonEncode({
          "name": name,
          "username": username,
          "role": role,
          "permissions": permissions,
        }),
      );

      debugPrint("📥 API Response (${response.statusCode}): ${response.body}");

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      return {
        "success": false,
        "message": body['message'] ?? "User update failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  // ================= GET USERS =================
  Future<Map<String, dynamic>> getUsersFromServer() async {
  
    try {
      final response = await http.get(
        Uri.parse(ApiConstants.users), // <-- make sure endpoint defined hai
        headers: await _headers(),
      );

      debugPrint("📥 GET USERS (${response.statusCode}): ${response.body}");

      final body = safeJson(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        return {'success': true, 'users': body['users']};
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to fetch users',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  // ================= CHANGE OWN PASSWORD =================
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(ApiConstants.accountPassword),
        headers: await _headers(),
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      );
      final body = safeJson(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return {'success': true, 'message': body['message']};
      }
      return {'success': false, 'error': body['error'] ?? 'Failed to change password'};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  // ================= UPDATE OWN PROFILE (display name only) =================
  // Email and username are immutable identifiers and are not editable.
  Future<Map<String, dynamic>> updateProfile({
    required String name,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(ApiConstants.accountProfile),
        headers: await _headers(),
        body: jsonEncode({'name': name}),
      );
      final body = safeJson(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return {'success': true, 'user': body['user'], 'message': body['message']};
      }
      return {'success': false, 'error': body['error'] ?? 'Failed to update profile'};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }
}
