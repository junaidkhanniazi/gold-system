import 'package:assan_jewel/models/user_model.dart';
import 'package:assan_jewel/services/local_subscription_service.dart';
import 'package:assan_jewel/services/local_user_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('B2 — offline clock-trust (SUB-04)', () {
    final synced = DateTime(2026, 6, 1, 12, 0, 0);

    test('never synced → not trusted', () {
      expect(LocalSubscriptionService.isOfflineTrustValid(null, synced), isFalse);
    });

    test('clock rolled back before last sync → not trusted (tamper)', () {
      final rolledBack = synced.subtract(const Duration(days: 2));
      expect(LocalSubscriptionService.isOfflineTrustValid(synced, rolledBack), isFalse);
    });

    test('within grace window → trusted', () {
      final soon = synced.add(const Duration(days: 3));
      expect(LocalSubscriptionService.isOfflineTrustValid(synced, soon), isTrue);
    });

    test('past grace window → not trusted', () {
      final late = synced.add(Duration(days: LocalSubscriptionService.offlineGraceDays + 1));
      expect(LocalSubscriptionService.isOfflineTrustValid(synced, late), isFalse);
    });
  });

  group('B4 — single-owner-per-device key identity', () {
    final svc = LocalUserService();
    User u({String role = 'owner', int? id, int? serverId, int? parentId}) => User(
          id: id,
          serverId: serverId,
          parentId: parentId,
          name: 'x',
          username: 'x',
          email: 'x@y.z',
          password: 'x',
          role: role,
          createdOn: DateTime(2026, 1, 1),
        );

    test('owner with serverId → server:<id>', () {
      expect(svc.computeOwnerKey(u(role: 'owner', serverId: 42)), 'server:42');
    });

    test('owner without serverId → local:<id>', () {
      expect(svc.computeOwnerKey(u(role: 'owner', id: 7)), 'local:7');
    });

    test('staff ties to its owner via parentId', () {
      expect(svc.computeOwnerKey(u(role: 'staff', id: 9, parentId: 42)), 'server:42');
    });

    test('two different owners produce different keys (no cross-tenant collision)', () {
      expect(svc.computeOwnerKey(u(role: 'owner', serverId: 1)) ==
          svc.computeOwnerKey(u(role: 'owner', serverId: 2)), isFalse);
    });
  });
}
