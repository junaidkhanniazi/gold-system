import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';

/// Network reachability helper.
///
/// `isConnected()` returns true only when the backend is actually reachable —
/// not merely "attached to a Wi-Fi" (which may have no internet / captive
/// portal / server down). This prevents sync attempts that fire into the void
/// and maximise the duplicate/half-sync window (audit SYNC-10). Results are
/// cached briefly so per-record sync gates don't each pay a network round-trip.
class NetworkHelper {
  static bool? _cached;
  static DateTime? _cachedAt;
  static const Duration _ttl = Duration(seconds: 10);

  /// Cheap pre-check: is any network interface up?
  static Future<bool> hasInterface() async {
    // connectivity_plus >= 6 returns a List<ConnectivityResult>.
    final result = await Connectivity().checkConnectivity();
    return result.any((r) => r != ConnectivityResult.none);
  }

  /// True only when the API responds. Cached for [_ttl].
  static Future<bool> isConnected() async {
    if (!await hasInterface()) {
      _cached = false;
      _cachedAt = DateTime.now();
      return false;
    }
    final now = DateTime.now();
    if (_cached != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < _ttl) {
      return _cached!;
    }
    bool ok = false;
    try {
      final resp = await http
          .get(Uri.parse('${ApiConstants.baseUrl}/health'))
          .timeout(const Duration(seconds: 3));
      ok = resp.statusCode == 200;
    } catch (_) {
      ok = false;
    }
    _cached = ok;
    _cachedAt = now;
    return ok;
  }

  /// Force the next isConnected() to re-probe (e.g. after a connectivity change).
  static void invalidate() {
    _cached = null;
    _cachedAt = null;
  }
}
