import 'package:assan_jewel/sync/sync_logic.dart';
import 'package:assan_jewel/sync/sync_repository.dart';

/// Server acknowledgement of a pushed row: maps the client uuid to the
/// server's own primary key so the client can cache `serverId`.
class ServerAck {
  final String uuid;
  final int? serverId;
  const ServerAck(this.uuid, this.serverId);
}

/// A deletion the server reports during a pull.
class DeletedRef {
  final String uuid;
  final String? deletedAt;
  const DeletedRef(this.uuid, this.deletedAt);
}

class TableChanges {
  final List<Map<String, dynamic>> upserts;
  final List<DeletedRef> deletions;
  const TableChanges({this.upserts = const [], this.deletions = const []});
}

class PullResult {
  final Map<String, TableChanges> tables;
  final String? serverTime;
  const PullResult({this.tables = const {}, this.serverTime});
}

/// Transport abstraction so the engine can be unit-tested with a fake server
/// and wired to the real REST backend in production.
abstract class SyncTransport {
  Future<List<ServerAck>> pushUpserts(String table, List<Map<String, dynamic>> rows);
  // tombstones: rows from sync_tombstones, each carrying rowUuid + cached serverId.
  Future<void> pushDeletes(String table, List<Map<String, dynamic>> tombstones);
  Future<PullResult> pull(String? since);
}

/// Orchestrated offline sync (audit SYNC-05): a single entry point that PUSHES
/// all pending local changes (deletes children-first, upserts parents-first,
/// with FK→uuid remapping) and then PULLS server changes (conflict-aware,
/// inbound FK remap). A run lock coalesces concurrent triggers.
class SyncEngine {
  final SyncRepository repo;
  final SyncTransport transport;
  bool _running = false;

  SyncEngine(this.repo, this.transport);

  bool get isRunning => _running;

  /// Returns the new pull cursor (server time) on success, or null if a sync
  /// was already in progress / nothing to advance.
  Future<String?> syncAll({String? since}) async {
    if (_running) return null;
    _running = true;
    try {
      // ---- PUSH: deletes first, children → parents (reverse dependency order)
      for (final table in syncPushOrder.reversed) {
        final dels = await repo.pendingTombstones(table);
        if (dels.isEmpty) continue;
        await transport.pushDeletes(table, dels);
        for (final r in dels) {
          await repo.clearTombstone(table, r['rowUuid'] as String);
        }
      }

      // ---- PUSH: upserts, parents → children (dependency order)
      for (final table in syncPushOrder) {
        await repo.ensureUuids(table); // stamp uuids on any rows missing one
        final ups = await repo.pendingUpserts(table);
        if (ups.isEmpty) continue;
        final payloads = <Map<String, dynamic>>[];
        for (final r in ups) {
          payloads.add(await repo.buildPushPayload(table, r));
        }
        final acks = await transport.pushUpserts(table, payloads);
        for (final a in acks) {
          await repo.markSynced(table, a.uuid, a.serverId);
        }
      }

      // ---- PULL: apply server changes in dependency order
      final result = await transport.pull(since);
      for (final table in syncPushOrder) {
        final changes = result.tables[table];
        if (changes == null) continue;
        for (final row in changes.upserts) {
          await repo.applyServerRow(table, row);
        }
        for (final del in changes.deletions) {
          await repo.applyServerDelete(table, del.uuid, del.deletedAt);
        }
      }
      return result.serverTime;
    } finally {
      _running = false;
    }
  }
}
