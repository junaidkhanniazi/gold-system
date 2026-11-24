import 'package:shared_preferences/shared_preferences.dart';

import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/sync/sync_status.dart';

/// Ready-to-wire entry point for the rebuilt offline sync engine (desktop).
///
/// Wire `SyncService.syncAll()` to: post-login, app-start, connectivity-regain,
/// and a single global "Sync now" action — replacing the scattered per-screen
/// sync buttons. Gated on reachability + token + the online-backup entitlement
/// (which the server also enforces). Persists the pull cursor across runs.
/// Every finished run is reported to [SyncMonitor] for the Sync screen.
///
/// NOTE: end-to-end behaviour must be smoke-tested on a desktop build before
/// switching providers over to it; the engine internals are unit-tested
/// (test/sync_*_test.dart) but the live network round-trip is not.
class SyncService {
  static SyncEngine? _engine;
  static RemoteSyncTransport? _transport;
  // v2: one full re-pull so rows mirrored before the pull matched by serverId
  // adopt the server's uuid (see SyncRepository.applyServerRow).
  static const _cursorKey = 'sync_cursor_v2';

  // Claimed before the first await, so two triggers (timer, reconnect,
  // login, "Sync now") can never interleave and clobber each other's record.
  static bool _busy = false;

  static bool get isRunning => _busy;

  static Future<SyncEngine> _engineFor() async {
    if (_engine != null) return _engine!;
    final db = await DatabaseService().database;
    final repo = SyncRepository(db);
    final transport = _transport = RemoteSyncTransport(repo, () async {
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

  /// Why this computer cannot sync right now, or null if it can. The server
  /// re-checks /sync too — never trust the client.
  static Future<String?> blockedReason() async {
    if (!PlatformHelper.isDesktop) return 'Sync runs on the desktop app only';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('auth_token') == null) return 'Not signed in';
    if (!await _hasOnlineBackup()) {
      return 'Online backup is not on this plan';
    }
    if (!await NetworkHelper.isConnected()) return 'No internet connection';
    return null;
  }

  static Future<bool> canSync() async => await blockedReason() == null;

  /// Re-count what is still only on this computer (local data only).
  static Future<void> refreshPending() async {
    if (!PlatformHelper.isDesktop) return;
    try {
      await SyncMonitor.instance.load(); // last session's problems, too
      final db = await DatabaseService().database;
      SyncMonitor.instance
          .setPending(await SyncPending.read(db, RemoteSyncTransport.pushTables));
    } catch (_) {}
  }

  /// Pending total left behind by the last change-triggered run that could
  /// not clear it (-1 = none). Stops a refused row retrying every few seconds;
  /// the periodic sync still retries it.
  static int _stuckPending = -1;

  /// Cheap local check, polled every few seconds: when something is waiting
  /// to go up, sync now instead of waiting for the periodic timer.
  static Future<void> syncIfPending() async {
    if (!PlatformHelper.isDesktop || _busy) return;
    try {
      final db = await DatabaseService().database;
      Future<int> pending() async =>
          (await SyncPending.read(db, RemoteSyncTransport.pushTables)).total;
      final before = await pending();
      if (before == 0 || before == _stuckPending) {
        if (before == 0) _stuckPending = -1;
        return;
      }
      await syncAll();
      final after = await pending();
      _stuckPending = after == 0 ? -1 : after;
    } catch (_) {}
  }

  /// Run a full pull-then-push cycle. Returns the new cursor, or null if it
  /// was gated out / already running / the pull failed. Safe to call from
  /// any trigger; [manual] marks a press of "Sync now" in the record.
  static Future<String?> syncAll({bool manual = false}) async {
    if (_busy) return null;
    _busy = true;
    try {
      return await _run(manual);
    } finally {
      _busy = false;
    }
  }

  static Future<String?> _run(bool manual) async {
    if (!await canSync()) return null;
    final prefs = await SharedPreferences.getInstance();
    final since = prefs.getString(_cursorKey);
    final engine = await _engineFor();

    final monitor = SyncMonitor.instance;
    await monitor.load();
    final db = await DatabaseService().database;
    final tables = RemoteSyncTransport.pushTables;
    final before = await SyncPending.read(db, tables);
    monitor.started();
    _transport!.issues.clear();
    String? cursor;
    try {
      cursor = await engine.syncAll(since: since);
      if (cursor != null) await prefs.setString(_cursorKey, cursor);
    } finally {
      await monitor.finished(
        newIssues: [...engine.errors, ..._transport!.issues],
        before: before,
        after: await SyncPending.read(db, tables),
        manual: manual,
      );
    }
    return cursor;
  }
}
