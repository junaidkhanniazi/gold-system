import 'package:shared_preferences/shared_preferences.dart';

import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';

/// Ready-to-wire entry point for the rebuilt offline sync engine (desktop).
///
/// Wire `SyncService.syncAll()` to: post-login, app-start, connectivity-regain,
/// and a single global "Sync now" action — replacing the scattered per-screen
/// sync buttons. Gated on reachability + token + the online-backup entitlement
/// (which the server also enforces). Persists the pull cursor across runs.
///
/// NOTE: end-to-end behaviour must be smoke-tested on a desktop build before
/// switching providers over to it; the engine internals are unit-tested
/// (test/sync_*_test.dart) but the live network round-trip is not.
class SyncService {
  static SyncEngine? _engine;
  static const _cursorKey = 'sync_cursor';

  static Future<SyncEngine> _engineFor() async {
    if (_engine != null) return _engine!;
    final db = await DatabaseService().database;
    final repo = SyncRepository(db);
    final transport = RemoteSyncTransport(repo, () async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('auth_token');
    });
    return _engine = SyncEngine(repo, transport);
  }

  /// Reads the cached plan's online-backup flag from the local subscription.
  static Future<bool> _hasOnlineBackup() async {
    try {
      final db = await DatabaseService().database;
      final rows = await db.query('local_subscription', limit: 1);
      return rows.isNotEmpty && (rows.first['hasOnlineBackup'] == 1);
    } catch (_) {
      return false;
    }
  }

  /// True only on desktop, when reachable, signed in, and the plan includes
  /// online backup (the server re-checks /sync too — never trust the client).
  static Future<bool> canSync() async {
    if (!PlatformHelper.isDesktop) return false;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null) return false;
    if (!await _hasOnlineBackup()) return false;
    return NetworkHelper.isConnected();
  }

  /// Run a full push-then-pull cycle. Returns the new cursor, or null if it
  /// was gated out / already running. Safe to call from any trigger.
  static Future<String?> syncAll() async {
    if (!await canSync()) return null;
    final prefs = await SharedPreferences.getInstance();
    final since = prefs.getString(_cursorKey);
    final engine = await _engineFor();
    final cursor = await engine.syncAll(since: since);
    if (cursor != null) await prefs.setString(_cursorKey, cursor);
    return cursor;
  }
}
