import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/json_parsers.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';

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

  Future<Map<String, String>> _headers() async {
    final t = await getToken();
    return {'Content-Type': 'application/json', 'Authorization': 'Bearer $t'};
  }

  @override
  Future<List<ServerAck>> pushUpserts(
      String table, List<Map<String, dynamic>> rows) async {
    final ep = _endpoint[table];
    if (ep == null) return const []; // pull-only / server-generated table
    final headers = await _headers();
    final acks = <ServerAck>[];

    for (final row in rows) {
      final uuid = row['uuid'] as String?;
      if (uuid == null) continue;
      final body = Map<String, dynamic>.from(row);

      // Sales push as a transactional nested unit (server recomputes + decrements).
      if (table == 'sales') {
        final saleId = row['id'];
        body['items'] = await repo.db.query('sale_items',
            where: 'saleId=? AND (isDeleted=0 OR isDeleted IS NULL)',
            whereArgs: [saleId]);
        body['payments'] = await repo.db.query('payments',
            where: 'saleId=? AND (isDeleted=0 OR isDeleted IS NULL)',
            whereArgs: [saleId]);
      }

      try {
        final resp = await http
            .post(Uri.parse('${baseUrl}/$ep'),
                headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 20));
        final data = safeJson(resp.body);
        final entity = data is Map ? data[_respKey[table]] : null;
        final serverId = entity is Map ? parseIntOrNull(entity['id']) : null;
        acks.add(ServerAck(uuid, serverId));
      } catch (_) {
        // Leave unsynced; the next run retries. Do not ack.
      }
    }
    return acks;
  }

  @override
  Future<void> pushDeletes(
      String table, List<Map<String, dynamic>> tombstones) async {
    final ep = _endpoint[table];
    if (ep == null) return;
    final headers = await _headers();
    for (final t in tombstones) {
      final serverId = t['serverId'];
      if (serverId == null) continue; // never reached the server; nothing to delete
      try {
        await http
            .delete(Uri.parse('${baseUrl}/$ep/$serverId'),
                headers: headers)
            .timeout(const Duration(seconds: 20));
      } catch (_) {}
    }
  }

  @override
  Future<PullResult> pull(String? since) async {
    final headers = await _headers();
    final qs = since != null ? '?since=${Uri.encodeQueryComponent(since)}' : '';
    final resp = await http
        .get(Uri.parse('${baseUrl}/sync/pull$qs'), headers: headers)
        .timeout(const Duration(seconds: 60));
    final data = safeJson(resp.body);
    if (data is! Map || data['tables'] is! Map) return const PullResult();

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
