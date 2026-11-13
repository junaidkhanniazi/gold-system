import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/auth_headers.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_logic.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/sync/sync_status.dart';

/// REST implementation of [SyncTransport].
///
/// PULL hits the new `/sync/pull` contract (uuid + parent uuids + deletions +
/// cursor). PUSH routes each row through the real resource endpoints so the
/// server's recompute / stock / credit / validation still runs — it does NOT
/// blanket-write tables. Server-generated children (sale_items, payments,
/// inventory_logs) and parent-managed tables are pull-only; sales are pushed as
/// a nested unit to the transactional /sales endpoint.
class RemoteSyncTransport implements SyncTransport {
  final SyncRepository repo;
  final Future<String?> Function() getToken;
  final String baseUrl;

  RemoteSyncTransport(this.repo, this.getToken, {String? baseUrl})
      : baseUrl = baseUrl ?? ApiConstants.baseUrl;

  static const Map<String, String> _endpoint = {
    'categories': 'categories',
    'customers': 'customers',
    'karigars': 'karigars',
    'gold_rates': 'gold-rates',
    'jewellery_items': 'items',
    'expenses': 'expenses',
    'sales': 'sales',
    'repairs': 'repairs',
    'custom_orders': 'custom-orders',
    'old_gold_purchases': 'old-gold',
    'exchanges': 'exchanges',
    'settings': 'settings',
    'customer_ledger_entries': 'customer-ledger-entries',
  };

  static const Map<String, String> _respKey = {
    'categories': 'category',
    'customers': 'customer',
    'karigars': 'karigar',
    'gold_rates': 'rate',
    'jewellery_items': 'item',
    'expenses': 'expense',
    'sales': 'sale',
    'repairs': 'repair',
    'custom_orders': 'order',
    'old_gold_purchases': 'purchase',
    'exchanges': 'exchange',
    'settings': 'data',
    'customer_ledger_entries': 'entry',
  };

  /// The tables this transport actually sends. Rows of any other table never
  /// leave `isSynced = 0`, so they must not be counted as "waiting".
  static Iterable<String> get pushTables => _endpoint.keys;

  /// Rows the last push left unsynced, and why. Cleared by the caller before
  /// a run.
  final List<SyncIssue> issues = [];

  Future<Map<String, String>> _headers() async {
    return AuthHeaders.json();
  }

  static bool _ok(int code) => code >= 200 && code < 300;

  /// A refusal, with the server's own reason when it gave one.
  static SyncHttpException _refusal(http.Response resp) {
    final data = safeJson(resp.body);
    final msg = data is Map ? (data['message'] ?? data['error']) : null;
    return SyncHttpException(resp.statusCode, msg?.toString());
  }

  /// A local parent reference → the parent's server id. [pending] only when
  /// the parent exists here but has not been pushed yet: a missing parent
  /// (deleted locally, or an empty reference) can never sync, so the row is
  /// sent as-is and the server's answer is shown instead of waiting for ever.
  Future<({bool pending, int? sid})> _parent(
      String table, Object? localId) async {
    if (localId == null) return (pending: false, sid: null);
    final r = await repo.db.query(table,
        columns: ['serverId'], where: 'id = ?', whereArgs: [localId], limit: 1);
    if (r.isEmpty) return (pending: false, sid: null);
    final sid = parseIntOrNull(r.first['serverId']);
    return (pending: sid == null, sid: sid);
  }

  @override
  Future<List<ServerAck>> pushUpserts(
      String table, List<Map<String, dynamic>> rows) async {
    final ep = _endpoint[table];
    if (ep == null) return const []; // pull-only / server-generated table
    final headers = await _headers();
    final acks = <ServerAck>[];
    if (table == 'sales') {
      // Lines/payments carry their uuid up so the server's copies match
      // these rows on the next pull instead of arriving as duplicates.
      await repo.ensureUuids('sale_items');
      await repo.ensureUuids('payments');
    }

    for (final row in rows) {
      final uuid = row['uuid'] as String?;
      if (uuid == null) continue;
      final label = '${row['name'] ?? row['invoiceNumber'] ?? row['title'] ?? uuid}';
      final body = Map<String, dynamic>.from(row);

      // The server resolves references by ITS ids, never by local SQLite ids.
      // A parent that has not reached the server yet holds this row back.
      String? waitingFor;
      for (final fkCol in (fkUuidFields[table] ?? const {}).keys) {
        if (row[fkCol] == null) continue;
        final parent = fkParentTable[fkCol]!;
        final ref = await _parent(parent, row[fkCol]);
        if (ref.pending) waitingFor ??= parent;
        body[fkCol] = ref.sid;
      }

      // Sales push as a transactional nested unit (server recomputes + decrements).
      if (table == 'sales') {
        final saleId = row['id'];
        final items = <Map<String, dynamic>>[];
        for (final it in await repo.db.query('sale_items',
            where: 'saleId=? AND (isDeleted=0 OR isDeleted IS NULL)',
            whereArgs: [saleId])) {
          final line = Map<String, dynamic>.from(it);
          final ref = await _parent('jewellery_items', it['itemId']);
          if (ref.pending) waitingFor ??= 'jewellery_items';
          line['itemId'] = ref.sid;
          items.add(line);
        }
        body['items'] = items;
        body['payments'] = await repo.db.query('payments',
            where: 'saleId=? AND (isDeleted=0 OR isDeleted IS NULL)',
            whereArgs: [saleId]);
      }

      if (waitingFor != null) {
        issues.add(SyncIssue.waiting(table, uuid, label, waitingFor));
        continue;
      }

      try {
        final resp = await http
            .post(Uri.parse('${baseUrl}/$ep'),
                headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 20));
        if (!_ok(resp.statusCode)) throw _refusal(resp); // stays unsynced
        final data = safeJson(resp.body);
        final entity = data is Map ? data[_respKey[table]] : null;
        final serverId = entity is Map ? parseIntOrNull(entity['id']) : null;
        acks.add(ServerAck(uuid, serverId));
      } catch (e) {
        // Stays unsynced; the next run retries.
        issues.add(SyncIssue.fromError(table, label, e, uuid: uuid));
      }
    }
    return acks;
  }

  /// Throws if any delete did not go through, so the engine keeps the
  /// tombstones. Re-sending one that did succeed is harmless: a 404 counts.
  @override
  Future<void> pushDeletes(
      String table, List<Map<String, dynamic>> tombstones) async {
    final ep = _endpoint[table];
    if (ep == null) return;
    final headers = await _headers();
    Object? firstFailure;
    for (final t in tombstones) {
      final serverId = t['serverId'];
      if (serverId == null) continue; // never reached the server; nothing to delete
      try {
        final resp = await http
            .delete(Uri.parse('${baseUrl}/$ep/$serverId'),
                headers: headers)
            .timeout(const Duration(seconds: 20));
        if (!_ok(resp.statusCode) && resp.statusCode != 404) {
          throw _refusal(resp);
        }
      } catch (e) {
        firstFailure ??= e;
      }
    }
    if (firstFailure != null) throw firstFailure;
  }

  @override
  Future<PullResult> pull(String? since) async {
    final headers = await _headers();
    final qs = since != null ? '?since=${Uri.encodeQueryComponent(since)}' : '';
    final resp = await http
        .get(Uri.parse('${baseUrl}/sync/pull$qs'), headers: headers)
        .timeout(const Duration(seconds: 60));
    // A refusal (401/402/500…) must not read as "nothing changed".
    if (!_ok(resp.statusCode)) throw _refusal(resp);
    final data = safeJson(resp.body);
    if (data is! Map || data['tables'] is! Map) {
      throw Exception('unexpected response from /sync/pull');
    }

    final tables = <String, TableChanges>{};
    (data['tables'] as Map).forEach((k, v) {
      if (v is! Map) return;
      final ups = ((v['upserts'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final dels = ((v['deletions'] as List?) ?? const [])
          .whereType<Map>()
          .map((d) => DeletedRef(d['uuid'] as String, d['deletedAt'] as String?))
          .toList();
      tables['$k'] = TableChanges(upserts: ups, deletions: dels);
    });
    return PullResult(tables: tables, serverTime: data['serverTime'] as String?);
  }
}
