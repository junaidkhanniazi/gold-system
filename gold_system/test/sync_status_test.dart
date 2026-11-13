import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('SyncIssue.problem says why in shopkeeper terms', () {
    SyncIssue issue(int? code, [String? msg]) =>
        SyncIssue(table: 'sales', label: 'INV-1', code: code, message: msg);

    test('no answer at all is a connection problem', () {
      expect(issue(null, 'SocketException').problem, SyncProblem.offline);
    });
    test('a held-back child is waiting, not failing', () {
      expect(
          SyncIssue.waiting('sales', 'u', 'INV-1', 'customers').problem,
          SyncProblem.waitingForParent);
    });
    test('401 / 402 are sign-in and plan', () {
      expect(issue(401, 'x').problem, SyncProblem.signedOut);
      expect(issue(402, 'x').problem, SyncProblem.planExpired);
    });
    test('a 403 our server explains is permission; a bare one is a firewall',
        () {
      expect(issue(403, 'No permission').problem, SyncProblem.notAllowed);
      expect(issue(403).problem, SyncProblem.firewall);
    });
    test('4xx is refused details, 5xx is a server error', () {
      expect(issue(400, 'Invalid item in sale').problem, SyncProblem.rejected);
      expect(issue(500, 'boom').problem, SyncProblem.serverError);
    });
    test('the readable line carries label, code and server reason', () {
      expect('${issue(400, 'Invalid category')}',
          'INV-1 — The server refused the details (400): Invalid category');
    });
    test('an HTTP exception keeps its code', () {
      final i = SyncIssue.fromError(
          'sync', 'Download', const SyncHttpException(402, 'Expired'));
      expect(i.code, 402);
      expect(i.problem, SyncProblem.planExpired);
    });
  });

  group('SyncPending.read', () {
    Future<Database> openDb() async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 10,
          onCreate: (db, _) async {
            await DatabaseService.buildBaseSchema(db);
            await DatabaseService.applySyncColumns(db);
            await DatabaseService.applyBranchColumns(db);
          },
        ),
      );
      addTearDown(db.close);
      return db;
    }

    test('counts only unsent rows of pushed tables, lists waiting sales',
        () async {
      final db = await openDb();
      final cust = await db.insert('customers',
          {'uuid': 'c', 'name': 'Ali', 'isSynced': 1, 'isDeleted': 0});
      await db.insert('sales', {
        'uuid': 's1', 'invoiceNumber': 'INV-1', 'customerId': cust,
        'finalAmount': 85000, 'isSynced': 0, 'isDeleted': 0,
      });
      await db.insert('sales', {
        'uuid': 's2', 'invoiceNumber': 'INV-2', 'finalAmount': 100,
        'isSynced': 1, 'isDeleted': 0,
      });
      // Never pushed by the engine — must not read as "waiting" for ever.
      await db.insert('sale_items', {'saleId': 1, 'isSynced': 0});

      final p = await SyncPending.read(db, RemoteSyncTransport.pushTables);

      expect(p.byTable, {'sales': 1});
      expect(p.total, 1);
      expect(p.salesTotal, 85000);
      expect(p.sales.single.invoice, 'INV-1');
      expect(p.sales.single.customer, 'Ali');
    });
  });

  group('SyncMonitor.finished', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SyncMonitor.instance.resetForTest();
    });

    SyncPending waiting(int n) => SyncPending(byTable: {'sales': n});

    test('a repeat failure keeps when it started and counts the tries',
        () async {
      final m = SyncMonitor.instance;
      final first = SyncIssue(
          table: 'sales', uuid: 'u', label: 'INV-1', code: 400,
          firstAt: DateTime(2026, 11, 1));
      await m.finished(
          newIssues: [first], before: waiting(1), after: waiting(1),
          manual: false);
      await m.finished(
          newIssues: [SyncIssue(table: 'sales', uuid: 'u', label: 'INV-1', code: 400)],
          before: waiting(1), after: waiting(1), manual: false);

      expect(m.issues.single.attempts, 2);
      expect(m.issues.single.firstAt, DateTime(2026, 11, 1));
    });

    test('a clean pass clears problems and stamps "everything sent"',
        () async {
      final m = SyncMonitor.instance;
      await m.finished(
          newIssues: [SyncIssue(table: 'sales', label: 'INV-1', code: 500)],
          before: waiting(2), after: waiting(1), manual: true);
      expect(m.lastCompleteAt, isNull);

      await m.finished(
          newIssues: const [], before: waiting(1),
          after: const SyncPending(), manual: false);

      expect(m.issues, isEmpty);
      expect(m.lastCompleteAt, isNotNull);
      expect(m.history.first.sent, 1);
      expect(m.history.first.complete, isTrue);
    });

    test('quiet background passes are not recorded', () async {
      final m = SyncMonitor.instance;
      await m.finished(
          newIssues: const [], before: const SyncPending(),
          after: const SyncPending(), manual: false);
      expect(m.history, isEmpty);
    });

    test('the record survives a restart', () async {
      final m = SyncMonitor.instance;
      await m.finished(
          newIssues: [SyncIssue(table: 'sales', label: 'INV-1', code: 401)],
          before: waiting(1), after: waiting(1), manual: true);

      m.resetForTest();
      await m.load();

      expect(m.issues.single.problem, SyncProblem.signedOut);
      expect(m.history.single.reason, SyncProblem.signedOut);
    });
  });
}
