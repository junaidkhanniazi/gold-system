import 'package:assan_jewel/sync/sync_logic.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/sync/sync_status.dart';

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

  /// What went wrong in the last run, one entry per failed step, for the UI.
  final List<SyncIssue> errors = [];

  SyncEngine(this.repo, this.transport);

  bool get isRunning => _running;

  /// Returns the new pull cursor (server time) on success, or null if a sync
  /// was already in progress or the pull failed.
  ///
  /// PULLS FIRST: a row mirrored by a per-domain provider only learns the
  /// server's uuid from the pull, and pushing it before that would create a
  /// second copy on the server under the locally-stamped uuid.
  Future<String?> syncAll({String? since}) async {
    if (_running) return null;
    _running = true;
    errors.clear();
    try {
      // ---- PULL: apply server changes in dependency order
      final PullResult result;
      try {
        result = await transport.pull(since);
      } catch (e) {
        errors.add(SyncIssue.fromError('sync', 'Download from server', e));
        return null; // unaligned uuids would duplicate on push — wait
      }
      // Tables whose pull did not fully apply: their uuids may still be
      // unaligned, so they are not pushed and the cursor is not advanced.
      final unapplied = <String>{};
      for (final table in syncPushOrder) {
        final changes = result.tables[table];
        if (changes == null) continue;
        final ok = await _guard(table, 'Applying server changes', () async {
          // A row deleted here whose delete has not gone up yet must not be
          // brought back. Tombstones may carry a pre-alignment uuid, so also
          // match on the server id.
          final dead = await repo.pendingTombstones(table);
          final deadUuids = dead.map((t) => t['rowUuid']).toSet();
          final deadIds = dead.map((t) => t['serverId']).whereType<int>().toSet();
          for (final row in changes.upserts) {
            if (deadUuids.contains(row['uuid']) ||
                deadIds.contains(row['serverId'] ?? row['id'])) {
              continue;
            }
            await repo.applyServerRow(table, row);
          }
          for (final del in changes.deletions) {
            await repo.applyServerDelete(table, del.uuid, del.deletedAt);
          }
        });
        if (!ok) unapplied.add(table);
      }

      // ---- PUSH: deletes first, children → parents (reverse dependency order)
      for (final table in syncPushOrder.reversed) {
        if (unapplied.contains(table)) continue;
        await _guard(table, 'Sending deletions', () async {
          final dels = await repo.pendingTombstones(table);
          if (dels.isEmpty) return;
          await transport.pushDeletes(table, dels);
          for (final r in dels) {
            await repo.clearTombstone(table, r['rowUuid'] as String);
          }
        });
      }

      // ---- PUSH: upserts, parents → children (dependency order)
      for (final table in syncPushOrder) {
        if (unapplied.contains(table)) continue;
        await _guard(table, 'Sending changes', () async {
          await repo.ensureUuids(table); // stamp uuids on any rows missing one
          final ups = await repo.pendingUpserts(table);
          if (ups.isEmpty) return;
          final payloads = <Map<String, dynamic>>[];
          for (final r in ups) {
            payloads.add(await repo.buildPushPayload(table, r));
          }
          final acks = await transport.pushUpserts(table, payloads);
          for (final a in acks) {
            await repo.markSynced(table, a.uuid, a.serverId);
          }
        });
      }
      return unapplied.isEmpty ? result.serverTime : null;
    } finally {
      _running = false;
    }
  }

  /// One table's failure is recorded and the run moves on to the next table.
  /// Returns false if the step failed.
  Future<bool> _guard(
      String table, String what, Future<void> Function() step) async {
    try {
      await step();
      return true;
    } catch (e) {
      errors.add(SyncIssue.fromError(table, what, e));
      return false;
    }
  }
}
