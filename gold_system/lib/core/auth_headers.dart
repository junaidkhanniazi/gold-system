import 'package:shared_preferences/shared_preferences.dart';

/// Shared HTTP headers for authenticated API calls.
/// Always send the active branch so the backend can isolate data.
class AuthHeaders {
  static const activeBranchKey = 'active_branch_id';

  static Future<Map<String, String>> json() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
    final branchId = prefs.getInt(activeBranchKey);
    if (branchId != null) {
      headers['X-Branch-Id'] = '$branchId';
    }
    return headers;
  }

  static Future<void> setActiveBranchId(int? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(activeBranchKey);
    } else {
      await prefs.setInt(activeBranchKey, id);
    }
  }

  static Future<int?> getActiveBranchId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(activeBranchKey);
  }
}
