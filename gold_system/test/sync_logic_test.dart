import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveMerge (pull conflict resolution)', () {
    test('no local row -> apply server', () {
      expect(
        resolveMerge(localExists: false, localIsSynced: 0),
        MergeDecision.applyServer,
      );
    });

    test('local clean -> apply server', () {
      expect(
        resolveMerge(
          localExists: true,
          localIsSynced: 1,
          localUpdatedAt: '2026-06-09T10:00:00',
          serverUpdatedAt: '2026-06-01T00:00:00',
        ),
        MergeDecision.applyServer,
      );
    });

    test('local pending + server newer -> apply server', () {
      expect(
        resolveMerge(
          localExists: true,
          localIsSynced: 0,
          localUpdatedAt: '2026-06-01T00:00:00',
          serverUpdatedAt: '2026-06-09T10:00:00',
        ),
        MergeDecision.applyServer,
      );
    });

    test('local pending + local newer -> keep local (no clobber)', () {
      expect(
        resolveMerge(
          localExists: true,
          localIsSynced: 0,
          localUpdatedAt: '2026-06-09T10:00:00',
          serverUpdatedAt: '2026-06-01T00:00:00',
        ),
        MergeDecision.keepLocal,
      );
    });

    test('local pending + equal timestamps -> keep local', () {
      expect(
        resolveMerge(
          localExists: true,
          localIsSynced: 0,
          localUpdatedAt: '2026-06-09T10:00:00',
          serverUpdatedAt: '2026-06-09T10:00:00',
        ),
        MergeDecision.keepLocal,
      );
    });
  });

  group('serverDeleteWins', () {
    test('clean local -> delete wins', () {
      expect(serverDeleteWins(localIsSynced: 1, serverDeletedAt: '2026-06-09'), isTrue);
    });
    test('pending local older than delete -> delete wins', () {
      expect(
        serverDeleteWins(
          localIsSynced: 0,
          localUpdatedAt: '2026-06-01',
          serverDeletedAt: '2026-06-09',
        ),
        isTrue,
      );
    });
    test('pending local newer than delete -> keep local', () {
      expect(
        serverDeleteWins(
          localIsSynced: 0,
          localUpdatedAt: '2026-06-09',
          serverDeletedAt: '2026-06-01',
        ),
        isFalse,
      );
    });
  });

  group('push order & dependency safety', () {
    test('every syncable table is in the push order exactly once', () {
      for (final t in DatabaseService.syncableTables) {
        expect(syncPushOrder.where((x) => x == t).length, 1,
            reason: '$t must appear exactly once in syncPushOrder');
      }
      expect(syncPushOrder.length, DatabaseService.syncableTables.length);
    });

    test('parents come before their children', () {
      int pos(String t) => syncPushOrder.indexOf(t);
      // A child must be pushed AFTER its parent so the parent uuid is resolvable.
      expect(pos('customers') < pos('sales'), isTrue);
      expect(pos('sales') < pos('sale_items'), isTrue);
      expect(pos('jewellery_items') < pos('sale_items'), isTrue);
      expect(pos('sales') < pos('payments'), isTrue);
      expect(pos('categories') < pos('jewellery_items'), isTrue);
      expect(pos('karigars') < pos('custom_orders'), isTrue);
      expect(pos('jewellery_items') < pos('inventory_logs'), isTrue);
    });
  });

  group('buildFkUuids (local FK id -> parent uuid)', () {
    test('sale_items maps saleId + itemId to uuids', () {
      final out = buildFkUuids(
        'sale_items',
        {'saleId': 5, 'itemId': 12},
        (parent, id) {
          if (parent == 'sales' && id == 5) return 'sale-uuid-5';
          if (parent == 'jewellery_items' && id == 12) return 'item-uuid-12';
          return null;
        },
      );
      expect(out['saleUuid'], 'sale-uuid-5');
      expect(out['itemUuid'], 'item-uuid-12');
    });

    test('null FK yields null uuid', () {
      final out = buildFkUuids('sales', {'customerId': null}, (_, __) => 'x');
      expect(out.containsKey('customerUuid'), isTrue);
      expect(out['customerUuid'], isNull);
    });

    test('table with no FK mapping returns empty', () {
      expect(buildFkUuids('categories', {'name': 'Rings'}, (_, __) => 'x'), isEmpty);
    });
  });
}
