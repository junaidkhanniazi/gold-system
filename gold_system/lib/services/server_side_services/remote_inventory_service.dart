import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/api_constants.dart';

class RemoteInventoryService {
  /// ================= GET TOKEN =================
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("auth_token");
  }

  // `MultipartFile.fromPath` defaults the content type to
  // `application/octet-stream`, which the backend's image filter rejects with a
  // 400. Set the real image MIME from the file extension so uploads succeed.
  static MediaType _imageMediaType(String path) {
    final ext = path.toLowerCase().split('.').last;
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'jpg':
      case 'jpeg':
      default:
        return MediaType('image', 'jpeg');
    }
  }

  /// ================= HEADERS =================
  Future<Map<String, String>> _headers() async {
    final token = await _getToken();

    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  /// =====================================================
  /// ===================== ITEMS =========================
  /// =====================================================

  /// ================= CREATE ITEM =================
  Future<Map<String, dynamic>> createItem(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.createItem),
        headers: await _headers(),
        body: jsonEncode(data),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Item creation failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= UPDATE ITEM =================
  Future<Map<String, dynamic>> updateItem(
    int id,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.put(
        Uri.parse("${ApiConstants.updateItem}/$id"),
        headers: await _headers(),
        body: jsonEncode(data),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Item update failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= DELETE ITEM =================
  Future<Map<String, dynamic>> deleteItem(int id) async {
    try {
      final response = await http.delete(
        Uri.parse("${ApiConstants.deleteItem}/$id"),
        headers: await _headers(),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Item delete failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= GET ALL ITEMS =================
  Future<List<dynamic>> getItems() async {
    try {

      debugPrint("objec34t");
      final response = await http.get(
        Uri.parse(ApiConstants.items),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);
        return body["items"] ?? [];
      }

      debugPrint(response.body);

      return [];
    } catch (e) {
      debugPrint("Get items error: $e");
      return [];
    }
  }

  /// ================= GET ITEM BY ID =================
  Future<Map<String, dynamic>?> getItemById(int id) async {
    try {
      final response = await http.get(
        Uri.parse("${ApiConstants.items}/$id"),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);
        return body["item"];
      }

      return null;
    } catch (e) {
      debugPrint("Get item error: $e");
      return null;
    }
  }

  /// =====================================================
  /// ===================== IMAGES ========================
  /// =====================================================

  /// ================= UPLOAD ITEM IMAGE =================
  Future<Map<String, dynamic>> uploadItemImage(
    int itemId,
    File imageFile,
  ) async {
    try {
      final token = await _getToken();

      final uri = Uri.parse("${ApiConstants.items}/$itemId/images");

      final request = http.MultipartRequest("POST", uri);

      request.headers["Authorization"] = "Bearer $token";

      request.files.add(
        await http.MultipartFile.fromPath(
          "image",
          imageFile.path,
          contentType: _imageMediaType(imageFile.path),
        ),
      );

      final response = await request.send();

      final responseData = await response.stream.bytesToString();

      final body = jsonDecode(responseData);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Image upload failed",
      };
    } catch (e) {
      return {"success": false, "message": "Upload error: $e"};
    }
  }

  /// ================= GET ITEM IMAGES =================
  Future<List<dynamic>> getItemImages(int itemId) async {
    try {
      final response = await http.get(
        Uri.parse("${ApiConstants.items}/$itemId/images"),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);
        return body["images"] ?? [];
      }

      return [];
    } catch (e) {
      debugPrint("Get images error: $e");
      return [];
    }
  }

  /// ================= DELETE IMAGE =================
  Future<Map<String, dynamic>> deleteItemImage(int imageId) async {
    try {
      final response = await http.delete(
        Uri.parse("${ApiConstants.deleteItemImage}/$imageId"),
        headers: await _headers(),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Delete image failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// =====================================================
  /// ===================== LOGS ==========================
  /// =====================================================

  /// ================= CREATE INVENTORY LOG =================
  Future<Map<String, dynamic>> createLog(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConstants.createInventoryLog),
        headers: await _headers(),
        body: jsonEncode(data),
      );

      final body = safeJson(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return body;
      }

      return {
        "success": false,
        "message": body["message"] ?? "Log creation failed",
      };
    } catch (e) {
      return {"success": false, "message": "Network error: $e"};
    }
  }

  /// ================= GET INVENTORY LOGS =================
  Future<List<dynamic>> getLogs() async {
    try {
      final response = await http.get(
        Uri.parse(ApiConstants.inventoryLogs),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = safeJson(response.body);
        return body["logs"] ?? [];
      }

      return [];
    } catch (e) {
      debugPrint("Get logs error: $e");
      return [];
    }
  }
}
