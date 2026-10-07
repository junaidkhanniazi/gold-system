// import 'dart:convert';
import 'package:assan_jewel/core/json_parsers.dart';
// import 'package:assan_jewel/core/api_constants.dart';
// import 'package:assan_jewel/models/plan_model.dart';
// import 'package:assan_jewel/models/subscription_model.dart';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;

// class RemoteSubscriptionService {
//   // ================= GET ALL PLANS =================
//   static Future<List<PlanModel>> getAllPlans() async {
//     final url = Uri.parse(ApiConstants.subscriptionPlans);

//     try {
//       final response = await http.get(url);

//       if (response.statusCode == 200) {
//         final Map<String, dynamic> decoded = safeJson(response.body);

//         if (decoded['success'] == true) {
//           final List data = decoded['plans'];

//           return data.map((e) => PlanModel.fromJson(e)).toList();
//         } else {
//           throw Exception("API returned success=false");
//         }
//       } else {
//         throw Exception(
//           "Failed to fetch plans | "
//           "Status: ${response.statusCode} | "
//           "Body: ${response.body}",
//         );
//       }
//     } catch (e) {
//       rethrow;
//     }
//   }

//   // ================= GET CURRENT SUBSCRIPTION =================
//   static Future<SubscriptionModel?> getMySubscription(String token) async {
//     final response = await http.get(
//       Uri.parse(ApiConstants.subscriptionMe),
//       headers: {'Authorization': 'Bearer $token'},
//     );

//     if (response.statusCode == 200) {
//       final data = safeJson(response.body);
//       if (data == null) return null;
//       debugPrint("Subscription Data: $data");
//       return SubscriptionModel.fromJson(data);
//     } else {
//       throw Exception('Failed to fetch subscription');
//     }
//   }

//   // ================= CHECK STATUS =================
//   static Future<Map<String, dynamic>> checkSubscriptionStatus(
//     String token,
//   ) async {
//     final response = await http.get(
//       Uri.parse(ApiConstants.subscriptionStatus),
//       headers: {'Authorization': 'Bearer $token'},
//     );

//     if (response.statusCode == 200) {
//       return safeJson(response.body);
//     } else {
//       throw Exception('Failed to check subscription status');
//     }
//   }

//   // ================= UPGRADE =================
//   static Future<void> requestPlanUpgrade({
//     required String token,
//     required String planId,
//     String? filePath,
//   }) async {
//     final uri = Uri.parse(ApiConstants.subscriptionUpgrade);
//     final request = http.MultipartRequest("POST", uri);

//     request.headers['Authorization'] = 'Bearer $token';
//     request.fields['planId'] = planId;

//     if (filePath != null) {
//       request.files.add(
//         await http.MultipartFile.fromPath('paymentProof', filePath),
//       );
//     }

//     final response = await http.Response.fromStream(await request.send());

//     if (response.statusCode != 200) {
//       throw Exception('Failed to request upgrade');
//     }
//   }

//   // ================= RENEW =================
//   static Future<void> renewSubscription({
//     required String token,
//     String? filePath,
//   }) async {
//     final uri = Uri.parse(ApiConstants.subscriptionRenew);
//     final request = http.MultipartRequest("POST", uri);

//     request.headers['Authorization'] = 'Bearer $token';

//     if (filePath != null) {
//       request.files.add(
//         await http.MultipartFile.fromPath('paymentProof', filePath),
//       );
//     }

//     final response = await http.Response.fromStream(await request.send());

//     if (response.statusCode != 200) {
//       throw Exception('Failed to renew subscription');
//     }
//   }

//   static Future<List<SubscriptionModel>> getSubscriptionHistory(
//     String token,
//   ) async {
//     final response = await http.get(
//       Uri.parse(ApiConstants.subscriptionHistory),
//       headers: {'Authorization': 'Bearer $token'},
//     );

//     if (response.statusCode == 200) {
//       final data = safeJson(response.body);
//       final List list = data['history'];
//       return list.map((e) => SubscriptionModel.fromJson(e)).toList();
//     } else {
//       throw Exception('Failed to fetch subscription history');
//     }
//   }
// }

import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/models/plan_model.dart';
import 'package:assan_jewel/models/subscription_model.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

class RemoteSubscriptionService {
  // ─────────────────────────────────────────────────────
  // Helper to print with timestamp & tag
  // ─────────────────────────────────────────────────────
  static void _log(String tag, String message) {
    final time = DateTime.now().toString().split('.')[0];
    debugPrint('[$time] 📡 $tag: $message');
  }

  // Map a file extension to its image MIME type. `http.MultipartFile.fromPath`
  // does NOT auto-detect the content type — it defaults to
  // `application/octet-stream`, which the backend's image filter rejects with a
  // 400 ("Only PNG, JPG, or WEBP images are allowed"). We must set it ourselves
  // so payment-proof uploads (upgrade / renew) are accepted.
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

  // ================= GET ALL PLANS =================
  /// One-time setup charge per extra branch, as last reported by the API.
  static double lastBranchSetupFee = 5000;

  static Future<List<PlanModel>> getAllPlans() async {
    final url = Uri.parse(ApiConstants.subscriptionPlans);
    _log('PLANS', '➡️ GET $url');

    try {
      final response = await http.get(url);
      _log('PLANS', '⬅️ Status: ${response.statusCode}');
      _log('PLANS', '📄 Body: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> decoded = safeJson(response.body);
        _log('PLANS', '🔍 Parsed: $decoded');

        if (decoded['success'] == true) {
          final List data = decoded['plans'];
          _log('PLANS', '✅ Fetched ${data.length} plans');
          // The per-extra-branch setup fee rides along with the plan list; cache
          // it so the pricing cards can quote the same figure the API charges.
          lastBranchSetupFee =
              double.tryParse('${decoded['branchSetupFee'] ?? ''}') ??
                  lastBranchSetupFee;
          return data.map((e) => PlanModel.fromJson(e)).toList();
        } else {
          _log('PLANS', '❌ API returned success=false');
          throw Exception("API returned success=false");
        }
      } else {
        _log('PLANS', '❌ Failed with status ${response.statusCode}');
        throw Exception(
          "Failed to fetch plans | Status: ${response.statusCode} | Body: ${response.body}",
        );
      }
    } catch (e) {
      _log('PLANS', '🔥 Exception: $e');
      rethrow;
    }
  }

  // ================= GET CURRENT SUBSCRIPTION =================
  static Future<SubscriptionModel?> getMySubscription(String token) async {
    final url = Uri.parse(ApiConstants.subscriptionMe);
    _log('GET SUB', '➡️ GET $url');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );
      _log('GET SUB', '⬅️ Status: ${response.statusCode}');
      _log('GET SUB', '📄 Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = safeJson(response.body);
        if (data == null || data is! Map) {
          _log('GET SUB', '⚠️ Null or invalid JSON returned');
          return null;
        }
        final sub = SubscriptionModel.fromJson(data as Map<String, dynamic>);
        _log(
          'GET SUB',
          '✅ Subscription loaded: plan=${sub.planName}, endDate=${sub.endDate}, status=${sub.status}',
        );
        return sub;
      } else {
        _log('GET SUB', '❌ Failed with status ${response.statusCode}');
        throw Exception('Failed to fetch subscription');
      }
    } catch (e) {
      _log('GET SUB', '🔥 Exception: $e');
      rethrow;
    }
  }

  // ================= CHECK STATUS =================
  static Future<Map<String, dynamic>> checkSubscriptionStatus(
    String token,
  ) async {
    final url = Uri.parse(ApiConstants.subscriptionStatus);
    _log('STATUS', '➡️ GET $url');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );
      _log('STATUS', '⬅️ Status: ${response.statusCode}');
      _log('STATUS', '📄 Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = safeJson(response.body);
        _log(
          'STATUS',
          '🔍 Parsed: state=${data['state']}, message=${data['message']}',
        );
        return data;
      } else {
        _log('STATUS', '❌ Failed with status ${response.statusCode}');
        throw Exception('Failed to check subscription status');
      }
    } catch (e) {
      _log('STATUS', '🔥 Exception: $e');
      rethrow;
    }
  }

  // ================= UPGRADE =================
  static Future<void> requestPlanUpgrade({
    required String token,
    required String planId,
    String? filePath,
  }) async {
    final uri = Uri.parse(ApiConstants.subscriptionUpgrade);
    _log('UPGRADE', '➡️ POST $uri (planId=$planId, file=$filePath)');

    try {
      final request = http.MultipartRequest("POST", uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['planId'] = planId;

      if (filePath != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'paymentProof',
            filePath,
            contentType: _imageMediaType(filePath),
          ),
        );
      }

      final response = await http.Response.fromStream(await request.send());
      _log('UPGRADE', '⬅️ Status: ${response.statusCode}');
      _log('UPGRADE', '📄 Body: ${response.body}');

      if (response.statusCode != 200) {
        _log('UPGRADE', '❌ Upgrade failed');
        throw Exception('Failed to request upgrade');
      } else {
        _log('UPGRADE', '✅ Upgrade request submitted');
      }
    } catch (e) {
      _log('UPGRADE', '🔥 Exception: $e');
      rethrow;
    }
  }

  // ================= RENEW =================
  static Future<void> renewSubscription({
    required String token,
    String? filePath,
  }) async {
    final uri = Uri.parse(ApiConstants.subscriptionRenew);
    _log('RENEW', '➡️ POST $uri');

    try {
      final request = http.MultipartRequest("POST", uri);
      request.headers['Authorization'] = 'Bearer $token';

      if (filePath != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'paymentProof',
            filePath,
            contentType: _imageMediaType(filePath),
          ),
        );
      }

      final response = await http.Response.fromStream(await request.send());
      _log('RENEW', '⬅️ Status: ${response.statusCode}');
      _log('RENEW', '📄 Body: ${response.body}');

      if (response.statusCode != 200) {
        _log('RENEW', '❌ Renew failed');
        throw Exception('Failed to renew subscription');
      } else {
        _log('RENEW', '✅ Renewal request submitted');
      }
    } catch (e) {
      _log('RENEW', '🔥 Exception: $e');
      rethrow;
    }
  }

  // ================= HISTORY =================
  static Future<List<SubscriptionModel>> getSubscriptionHistory(
    String token,
  ) async {
    final url = Uri.parse(ApiConstants.subscriptionHistory);
    _log('HISTORY', '➡️ GET $url');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );
      _log('HISTORY', '⬅️ Status: ${response.statusCode}');
      _log('HISTORY', '📄 Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = safeJson(response.body);
        final List list = data['history'];
        _log('HISTORY', '✅ Fetched ${list.length} history entries');
        return list.map((e) => SubscriptionModel.fromJson(e)).toList();
      } else {
        _log('HISTORY', '❌ Failed with status ${response.statusCode}');
        throw Exception('Failed to fetch subscription history');
      }
    } catch (e) {
      _log('HISTORY', '🔥 Exception: $e');
      rethrow;
    }
  }
}
