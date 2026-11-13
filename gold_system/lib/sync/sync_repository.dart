import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/uuid_util.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_logic.dart';

/// Generic, table-agnostic sync operations over the shared row convention
/// (uuid / serverId / isSynced / isDeleted / deletedAt / updatedAt). The
/// SyncEngine drives these for every syncable table, so per-domain local
/// services don't each need bespoke sync code. All conflict resolution and
/// FK remapping flows through the pure functions in sync_logic.dart.
class SyncRepository {
  final DatabaseExecutor db;
  final Map<String, List<String>> _colCache = {};

  SyncRepository(this.db);

  Future<List<String>> _columns(String table) async {
    final cached = _colCache[table];
    if (cached != null) return cached;
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final cols = info.map((r) => r['name'] as String).toList();
    _colCache[table] = cols;
    return cols;
  }

  String nowIso() => DateTime.now().toUtc().toIso8601String();

  /// Stamp a client uuid on any local row missing one (e.g. rows created
  /// through the per-domain services that don't yet set uuid). Runs before a
  /// push so every outbound row has a stable idempotency key (SYNC-01).
  Future<void> ensureUuids(String table) async {
    final rows = await db.query(table,
        columns: ['id'], where: "uuid IS NULL OR uuid = ''");
    for (final r in rows) {
      await db.update(table, {'uuid': newUuid()},
          where: 'id = ?', whereArgs: [r['id']]);
    }
  }

  /// Rows created/updated locally and not yet pushed (excludes tombstones).
  Future<List<Map<String, dynamic>>> pendingUpserts(String table) {
    return db.query(table,
        where:
            '(isSynced = 0 OR isSynced IS NULL) AND (isDeleted = 0 OR isDeleted IS NULL)');
  }

  /// Tombstones (offline deletes) not yet pushed, for a table.
  Future<List<Map<String, dynamic>>> pendingTombstones(String table) {
    return db.query('sync_tombstones',
        where: 'tableName = ?', whereArgs: [table]);
  }

  /// Drop a tombstone after its delete has been pushed.
  Future<void> clearTombstone(String table, String uuid) async {
    await db.delete('sync_tombstones',
        where: 'tableName = ? AND rowUuid = ?', whereArgs: [table, uuid]);
  }

  Future<String?> uuidForId(String table, int id) async {
    final r = await db.query(table,
        columns: ['uuid'], where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : r.first['uuid'] as String?;
  }

  Future<int?> idForUuid(String table, String uuid) async {
    final r = await db.query(table,
        columns: ['id'], where: 'uuid = ?', whereArgs: [uuid], limit: 1);
    return r.isEmpty ? null : r.first['id'] as int?;
  }

  /// The server's primary key cached on a local row (for delete routing).
  Future<int?> serverIdForUuid(String table, String uuid) async {
    final r = await db.query(table,
        columns: ['serverId'], where: 'uuid = ?', whereArgs: [uuid], limit: 1);
    return r.isEmpty ? null : r.first['serverId'] as int?;
  }

  /// Mark a pushed row as synced and cache the server's id.
  Future<void> markSynced(String table, String uuid, int? serverId) async {
    final data = <String, dynamic>{'isSynced': 1};
    if (serverId != null) data['serverId'] = serverId;
    await db.update(table, data, where: 'uuid = ?', whereArgs: [uuid]);
  }

  /// Record a tombstone for an offline delete, then HARD-delete the row. Hard
  /// delete keeps the UI read-path free of any isDeleted filtering; the
  /// tombstone lets the sync engine propagate the delete to the server (SYNC-02).
  Future<void> tombstoneAndDelete(String table, int id) async {
    final rows = await db.query(table,
        columns: ['uuid', 'serverId'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isNotEmpty) {
      final uuid = rows.first['uuid'] as String?;
      final serverId = rows.first['serverId'] as int?;
      if (uuid != null) {
        await db.insert(
          'sync_tombstones',
          {
            'tableName': table,
            'rowUuid': uuid,
            'serverId': serverId,
            'deletedAt': nowIso(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// Static convenience for the per-domain local services (which hold a
  /// Database directly): record a tombstone + hard-delete in one call.
  static Future<int> tombstoneDelete(
      DatabaseExecutor db, String table, int id) async {
    await SyncRepository(db).tombstoneAndDelete(table, id);
    return 1;
  }

  /// Record a tombstone for a row about to be (hard-)deleted, looked up by local
  /// id. Local service delete methods call this BEFORE their existing delete so
  /// the offline delete still propagates to the server on the next sync.
  /// No-op if the row has no uuid (never tracked) or doesn't exist.
  static Future<void> recordTombstoneById(String table, int id) async {
    final db = await DatabaseService().database;
    final rows = await db.query(table,
        columns: ['uuid', 'serverId'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final uuid = rows.first['uuid'] as String?;
    if (uuid == null) return;
    await db.insert(
      'sync_tombstones',
      {
        'tableName': table,
        'rowUuid': uuid,
        'serverId': rows.first['serverId'],
        'deletedAt': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Build the outbound payload for a local row: entity columns + uuid + parent
  /// uuids (FK remap) so the server can resolve references without local ids
  /// (SYNC-03).
  Future<Map<String, dynamic>> buildPushPayload(
      String table, Map<String, dynamic> row) async {
    final payload = Map<String, dynamic>.from(row);
    final fields = fkUuidFields[table];
    if (fields != null) {
      for (final entry in fields.entries) {
        final fkCol = entry.key;
        final uuidField = entry.value;
        final raw = row[fkCol];
        if (raw == null) {
          payload[uuidField] = null;
          continue;
        }
        final id = raw is int ? raw : int.tryParse('$raw');
        final parent = fkParentTable[fkCol];
        payload[uuidField] =
            (id == null || parent == null) ? null : await uuidForId(parent, id);
      }
    }
    return payload;
  }

  /// Apply an inbound server row with conflict resolution (SYNC-06) and inbound
  /// FK remap (parent uuid → local id). `serverRow` must include `uuid`,
  /// `updatedAt`, optionally `serverId`/`id`, and any parent uuids.
  Future<void> applyServerRow(String table, Map<String, dynamic> serverRow) async {
    final uuid = serverRow['uuid'] as String?;
    if (uuid == null) return;
    final cols = await _columns(table);

    var existing =
        await db.query(table, where: 'uuid = ?', whereArgs: [uuid], limit: 1);
    // A row first mirrored by a per-domain provider has the server's id cached
    // but a locally-stamped uuid. Match it by serverId and adopt the server's
    // uuid, or the pull inserts a duplicate and child FKs stop resolving.
    final sid = serverRow['serverId'] ?? serverRow['id'];
    if (existing.isEmpty && sid != null && cols.contains('serverId')) {
      existing = await db.query(table,
          where: 'serverId = ?', whereArgs: [sid], limit: 1);
      if (existing.isNotEmpty) {
        await db.update(table, {'uuid': uuid},
            where: 'id = ?', whereArgs: [existing.first['id']]);
      }
    }
    final localExists = existing.isNotEmpty;
    final localIsSynced =
        localExists ? ((existing.first['isSynced'] as int?) ?? 0) : 1;
    final localUpdatedAt =
        localExists ? existing.first['updatedAt'] as String? : null;

    final decision = resolveMerge(
      localExists: localExists,
      localIsSynced: localIsSynced,
      localUpdatedAt: localUpdatedAt,
      serverUpdatedAt: serverRow['updatedAt'] as String?,
    );
    if (decision == MergeDecision.keepLocal) return;

    // Map server fields onto existing local columns only.
    final data = <String, dynamic>{};
    for (final c in cols) {
      if (c == 'id') continue; // never overwrite the local PK
      if (serverRow.containsKey(c)) data[c] = serverRow[c];
    }
    // server's own id → local serverId cache
    if (cols.contains('serverId') && sid != null) data['serverId'] = sid;

    // inbound FK remap: parent uuid → local id
    final fkFields = fkUuidFields[table];
    if (fkFields != null) {
      for (final entry in fkFields.entries) {
        final fkCol = entry.key;
        final uuidField = entry.value;
        final parentUuid = serverRow[uuidField] as String?;
        final parent = fkParentTable[fkCol];
        if (parentUuid != null && parent != null) {
          final localParentId = await idForUuid(parent, parentUuid);
          data[fkCol] = localParentId; // null if parent not yet present
        }
      }
    }

    // Cache jewellery images locally so they render offline on desktop. On any
    // failure we keep the remote path (still loads when online).
    if (table == 'jewellery_images' && data['imagePath'] is String) {
      final local = await _cacheImage(uuid, data['imagePath'] as String);
      if (local != null) data['imagePath'] = local;
    }

    data['uuid'] = uuid;
    data['isSynced'] = 1;
    if (cols.contains('isDeleted')) {
      data['isDeleted'] = serverRow['isDeleted'] ?? 0;
    }

    if (localExists) {
      await db.update(table, data, where: 'uuid = ?', whereArgs: [uuid]);
    } else {
      await db.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// Download a server image to a local file so it displays offline. Returns the
  /// local path, or null to keep the remote path. Guarded so it never breaks a
  /// pull (and is a no-op in headless tests where path_provider is unavailable).
  Future<String?> _cacheImage(String uuid, String remotePath) async {
    try {
      if (remotePath.isEmpty) return null;
      if (remotePath.startsWith('/') && File(remotePath).existsSync()) {
        return remotePath; // already a local absolute path
      }
      final url = remotePath.startsWith('http')
          ? remotePath
          : '${ApiConstants.baseImageUrl}$remotePath';
      final dir = await getApplicationSupportDirectory();
      final imgDir = Directory(p.join(dir.path, 'sync_images'));
      if (!imgDir.existsSync()) imgDir.createSync(recursive: true);
      final ext = p.extension(remotePath).isNotEmpty
          ? p.extension(remotePath)
          : '.img';
      final file = File(p.join(imgDir.path, '$uuid$ext'));
      if (file.existsSync()) return file.path;
      final resp =
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        await file.writeAsBytes(resp.bodyBytes);
        return file.path;
      }
    } catch (_) {/* keep remote path */}
    return null;
  }

  /// Apply an inbound server deletion (tombstone) with conflict resolution.
  Future<void> applyServerDelete(
      String table, String uuid, String? deletedAt) async {
    final existing =
        await db.query(table, where: 'uuid = ?', whereArgs: [uuid], limit: 1);
    if (existing.isEmpty) return;
    final localIsSynced = (existing.first['isSynced'] as int?) ?? 0;
    final localUpdatedAt = existing.first['updatedAt'] as String?;
    if (!serverDeleteWins(
      localIsSynced: localIsSynced,
      localUpdatedAt: localUpdatedAt,
      serverDeletedAt: deletedAt,
    )) {
      return;
    }
    // Hard-delete locally so it leaves the UI immediately (no read filtering).
    await db.delete(table, where: 'uuid = ?', whereArgs: [uuid]);
  }
}
