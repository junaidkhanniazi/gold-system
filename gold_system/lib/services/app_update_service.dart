import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/api_constants.dart';
import '../core/app_constants.dart';

/// Result of a single update check.
class AppUpdateInfo {
  AppUpdateInfo({
    required this.available,
    this.latestVersion,
    this.downloadUrl,
    this.fileName,
    this.fileSize,
    this.notes,
    this.isMandatory = false,
  });

  final bool available;
  final String? latestVersion;
  final String? downloadUrl;
  final String? fileName;
  final int? fileSize;
  final String? notes;
  final bool isMandatory;

  factory AppUpdateInfo.none() => AppUpdateInfo(available: false);
}

/// Asks the backend for the latest desktop installer matching the
/// current platform, compares it against [AppConstants.appVersion], and
/// returns an [AppUpdateInfo] the UI can show in a popup.
///
/// On any failure (no internet, server down, bad JSON) we silently
/// return `AppUpdateInfo.none()` — never block the user from using the
/// app because the update check failed.
class AppUpdateService {
  AppUpdateService._();

  static String? _detectPlatform() {
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isLinux) return 'linux';
    return null;
  }

  /// Higher → newer. Strips pre-release suffixes (`1.0.0-beta` → 1.0.0).
  static int _compareSemver(String a, String b) {
    List<int> norm(String s) =>
        s.split(RegExp(r'[-+]')).first.split('.').map((p) {
          final i = int.tryParse(p);
          return i ?? 0;
        }).toList();
    final aa = norm(a), bb = norm(b);
    final n = aa.length > bb.length ? aa.length : bb.length;
    for (var i = 0; i < n; i++) {
      final x = i < aa.length ? aa[i] : 0;
      final y = i < bb.length ? bb[i] : 0;
      if (x != y) return x - y;
    }
    return 0;
  }

  /// Checks the backend for a newer build. Quietly returns
  /// [AppUpdateInfo.none] on any error.
  static Future<AppUpdateInfo> check() async {
    final platform = _detectPlatform();
    if (platform == null) return AppUpdateInfo.none();

    try {
      final uri = Uri.parse(
        '${ApiConstants.releaseLatest}?platform=$platform',
      );
      final response = await http.get(uri).timeout(
            const Duration(seconds: 6),
            onTimeout: () => http.Response('{}', 408),
          );
      if (response.statusCode != 200) return AppUpdateInfo.none();

      final body = jsonDecode(response.body);
      if (body is! Map || body['latest'] is! Map) {
        return AppUpdateInfo.none();
      }
      final latest = Map<String, dynamic>.from(body['latest']);
      final latestVersion = (latest['version'] ?? '').toString();
      if (latestVersion.isEmpty) return AppUpdateInfo.none();
      if (_compareSemver(latestVersion, AppConstants.appVersion) <= 0) {
        return AppUpdateInfo.none();
      }

      final relPath = (latest['downloadUrl'] ?? '').toString();
      // The backend returns a relative path (/uploads/releases/...).
      // Stitch it onto the API base so the desktop can hit it directly.
      final origin = Uri.parse(ApiConstants.baseUrl)
          .replace(path: '', query: '')
          .toString();
      final downloadUrl =
          relPath.startsWith('http') ? relPath : '$origin$relPath';

      return AppUpdateInfo(
        available: true,
        latestVersion: latestVersion,
        downloadUrl: downloadUrl,
        fileName: latest['fileName']?.toString(),
        fileSize: latest['fileSize'] is num
            ? (latest['fileSize'] as num).toInt()
            : int.tryParse('${latest['fileSize']}'),
        notes: latest['notes']?.toString(),
        isMandatory: latest['isMandatory'] == true,
      );
    } catch (_) {
      return AppUpdateInfo.none();
    }
  }
}
