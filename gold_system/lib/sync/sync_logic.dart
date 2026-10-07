// Pure, side-effect-free sync algorithms (unit-tested in
// test/sync_logic_test.dart). Keeping these out of the I/O layer lets us prove
// the risky bits — conflict resolution, dependency ordering, FK→uuid mapping —
// without a database or network.

enum MergeDecision { applyServer, keepLocal }

bool _isAfter(String? a, String? b) {
  final da = DateTime.tryParse(a ?? '');
  final db = DateTime.tryParse(b ?? '');
  if (da == null) return false;
  if (db == null) return true;
  return da.isAfter(db);
}

/// Decide whether a pulled server row should overwrite the local row
/// (audit SYNC-06). Rules:
///  - no local row, or local is clean (isSynced=1) → server wins;
///  - local has a pending change (isSynced=0) → server wins ONLY if strictly
///    newer by updatedAt (last-write-wins); otherwise keep local so the next
///    push sends the local change up. This is the fix for "pull clobbers
///    unpushed local edits".
MergeDecision resolveMerge({
  required bool localExists,
  required int localIsSynced,
  String? localUpdatedAt,
  String? serverUpdatedAt,
}) {
  if (!localExists) return MergeDecision.applyServer;
  if (localIsSynced == 1) return MergeDecision.applyServer;
  if (_isAfter(serverUpdatedAt, localUpdatedAt)) return MergeDecision.applyServer;
  return MergeDecision.keepLocal;
}

/// Should a pulled tombstone (server deletion) win over the local row?
/// Yes unless the local row has a newer pending edit.
bool serverDeleteWins({
  required int localIsSynced,
  String? localUpdatedAt,
  String? serverDeletedAt,
}) {
  if (localIsSynced == 1) return true;
  return _isAfter(serverDeletedAt, localUpdatedAt);
}

/// Push order: parents before children so a child never references a parent the
/// server hasn't seen yet (audit SYNC-03/SYNC-05). Deletes are pushed in
/// reverse (children first).
const List<String> syncPushOrder = [
  'users',
  'branches',
  'customers',
  'categories',
  'karigars',
  'suppliers',
  'jewellery_items',
  'gold_rates',
  'expenses',
  'settings',
  'permissions',
  'jewellery_images',
  'installment_plans',
  'old_gold_purchases',
  'exchanges',
  'repairs',
  'custom_orders',
  'karigar_work',
  'customer_ledger_entries',
  'sales',
  'sale_items',
  'payments',
  'installment_payments',
  'inventory_logs',
];

/// For each table, the local FK column → the uuid field name sent in the sync
/// payload. The push resolves the local FK id to the parent's uuid; the server
/// resolves the uuid back to its own PK (audit SYNC-03 — no dangling FKs).
const Map<String, Map<String, String>> fkUuidFields = {
  'jewellery_items': {'categoryId': 'categoryUuid'},
  'jewellery_images': {'itemId': 'itemUuid'},
  'sales': {'customerId': 'customerUuid'},
  'sale_items': {'saleId': 'saleUuid', 'itemId': 'itemUuid'},
  'payments': {'saleId': 'saleUuid'},
  'old_gold_purchases': {'customerId': 'customerUuid'},
  'exchanges': {'customerId': 'customerUuid'},
  'repairs': {'customerId': 'customerUuid'},
  'custom_orders': {'customerId': 'customerUuid', 'karigarId': 'karigarUuid'},
  'karigar_work': {'karigarId': 'karigarUuid'},
  'installment_plans': {'customerId': 'customerUuid'},
  'installment_payments': {'planId': 'planUuid'},
  'inventory_logs': {'itemId': 'itemUuid', 'referenceId': 'referenceUuid'},
  'customer_ledger_entries': {'customerId': 'customerUuid'},
};

/// Which parent table a given FK column points at — used by the push to look up
/// the parent uuid in the right table.
const Map<String, String> fkParentTable = {
  'categoryId': 'categories',
  'itemId': 'jewellery_items',
  'customerId': 'customers',
  'karigarId': 'karigars',
  'saleId': 'sales',
  'planId': 'installment_plans',
  'referenceId': 'sales',
};

/// Build the FK-uuid additions for a row, given a resolver that maps
/// (parentTable, localId) → parent uuid (or null if unknown). Pure: the caller
/// supplies the lookup. Returns a map of `<fk>Uuid` → uuid to merge into the
/// outbound payload.
Map<String, String?> buildFkUuids(
  String table,
  Map<String, dynamic> row,
  String? Function(String parentTable, int localId) resolveUuid,
) {
  final out = <String, String?>{};
  final fields = fkUuidFields[table];
  if (fields == null) return out;
  fields.forEach((fkCol, uuidField) {
    final raw = row[fkCol];
    if (raw == null) {
      out[uuidField] = null;
      return;
    }
    final id = raw is int ? raw : int.tryParse('$raw');
    final parent = fkParentTable[fkCol];
    out[uuidField] = (id == null || parent == null) ? null : resolveUuid(parent, id);
  });
  return out;
}
