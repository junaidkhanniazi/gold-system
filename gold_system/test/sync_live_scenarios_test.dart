@Tags(['live'])
library;

import 'dart:convert';

import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/sync/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// LIVE: the shop's real complaints, replayed against a backend on localhost
/// with a desktop (local SQLite + the real engine/transport) on one side and
/// the mobile app (plain REST calls) on the other.
///
/// Needs the backend on :3000 and a LOCAL owner `synctest@local.test` /
/// `synctest123` with an online-backup plan. Skips when unreachable.
///   flutter test test/sync_live_scenarios_test.dart
const String api = 'http://localhost:3000/api/v1';
const String login = 'synctest@local.test';
const String password = 'synctest123';

void main() {
  // No TestWidgetsFlutterBinding here: it fakes every HTTP call with a 400.
  sqfliteFfiInit();

  late String token;
  late Database db;
  late SyncEngine engine;
  late RemoteSyncTransport transport;
  String? cursor;
  final tag = DateTime.now().millisecondsSinceEpoch.toString();
  var reachable = true;

  Map<String, String> headers() =>
      {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};

  // What the mobile app does: talk to the API directly.
  Future<Map<String, dynamic>> mobileGet(String path) async => jsonDecode(
      (await http.get(Uri.parse('$api/$path'), headers: headers())).body);
  Future<Map<String, dynamic>> mobilePost(String path, Map body) async {
    final r = await http.post(Uri.parse('$api/$path'),
        headers: headers(), body: jsonEncode(body));
    expect(r.statusCode, inInclusiveRange(200, 299), reason: r.body);
    return jsonDecode(r.body);
  }

  // What the desktop does every 2 minutes.
  Future<void> desktopSync() async {
    transport.issues.clear();
    final next = await engine.syncAll(since: cursor);
    if (next != null) cursor = next;
  }

  setUpAll(() async {
    try {
      final r = await http
          .post(Uri.parse('$api/auth/login'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'login': login, 'password': password}))
          .timeout(const Duration(seconds: 5));
      token = (jsonDecode(r.body) as Map)['token'] as String;
    } catch (e) {
      reachable = false;
      return;
    }
    SharedPreferences.setMockInitialValues({'auth_token': token});
    db = await databaseFactoryFfi.openDatabase(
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
    final repo = SyncRepository(db);
    transport = RemoteSyncTransport(repo, () async => token, baseUrl: api);
    engine = SyncEngine(repo, transport);
    await desktopSync(); // first full pull, like a fresh install
  });

  tearDownAll(() async {
    if (reachable) await db.close();
  });

  bool skip() {
    if (!reachable) markTestSkipped('backend not reachable at $api');
    return !reachable;
  }

  test('1. a sale made on the desktop offline shows on mobile, with its links',
      () async {
    if (skip()) return;
    final catId = await db.insert('categories', {'name': 'Rings $tag', 'isSynced': 0});
    final custId = await db.insert('customers', {'name': 'Ali $tag', 'isSynced': 0});
    final itemId = await db.insert('jewellery_items', {
      'name': 'Ring $tag', 'categoryId': catId, 'quantity': 3,
      'netWeight': 2.5, 'salePrice': 1000, 'isSynced': 0,
    });
    final saleId = await db.insert('sales', {
      'invoiceNumber': 'INV-$tag', 'customerId': custId,
      'totalAmount': 1000, 'finalAmount': 1000, 'remainingAmount': 0,
      'paymentMethod': 'Cash', 'isSynced': 0,
    });
    await db.insert('sale_items', {
      'saleId': saleId, 'itemId': itemId, 'weight': 2.5, 'price': 1000,
      'quantity': 1, 'isSynced': 0,
    });
    await db.insert('payments',
        {'saleId': saleId, 'amount': 1000, 'method': 'Cash', 'isSynced': 0});

    await desktopSync();

    expect(engine.errors, isEmpty, reason: '${engine.errors}');
    expect(transport.issues, isEmpty, reason: '${transport.issues}');
    final sales = (await mobileGet('sales'))['sales'] as List;
    final sale = sales.firstWhere((s) => s['invoiceNumber'] == 'INV-$tag');
    final cats = (await mobileGet('categories'))['categories'] as List;
    final cat = cats.firstWhere((c) => c['name'] == 'Rings $tag');
    final items = (await mobileGet('items'))['items'] as List;
    final item = items.firstWhere((i) => i['name'] == 'Ring $tag');
    expect(item['categoryId'], cat['id'], reason: 'item kept its category');
    final custs = (await mobileGet('customers'))['customers'] as List;
    final cust = custs.firstWhere((c) => c['name'] == 'Ali $tag');
    expect(sale['customerId'], cust['id'], reason: 'sale kept its customer');
    final local = (await db.query('sales', where: 'id=?', whereArgs: [saleId])).single;
    expect(local['isSynced'], 1);
    expect(local['serverId'], sale['id']);
  });

  test('2. syncing again does not duplicate the sale on the server', () async {
    if (skip()) return;
    await desktopSync();
    await desktopSync();
    final sales = (await mobileGet('sales'))['sales'] as List;
    expect(sales.where((s) => s['invoiceNumber'] == 'INV-$tag').length, 1);
    final local = await db.query('sales', where: 'invoiceNumber=?', whereArgs: ['INV-$tag']);
    expect(local.length, 1, reason: 'no duplicate on the desktop either');
  });

  test('3. a row the old provider path mirrored (no uuid) is not duplicated by the pull',
      () async {
    if (skip()) return;
    // The provider posts without a uuid, then caches the server id locally.
    final created = await mobilePost('categories', {'name': 'Chains $tag'});
    final sid = created['category']['id'];
    await db.insert('categories',
        {'name': 'Chains $tag', 'serverId': sid, 'isSynced': 1});

    // The pull only returns rows changed after the cursor, so do a full one —
    // exactly what the one-time cursor reset does on the first run.
    cursor = null;
    await desktopSync();

    final rows = await db.query('categories',
        where: 'name=?', whereArgs: ['Chains $tag']);
    expect(rows.length, 1);
    expect(rows.single['uuid'], created['category']['uuid']);
  });

  test('4. an item added on mobile reaches the desktop under the right category',
      () async {
    if (skip()) return;
    final cats = (await mobileGet('categories'))['categories'] as List;
    final serverCat = cats.firstWhere((c) => c['name'] == 'Chains $tag');
    await mobilePost('items', {
      'name': 'Chain $tag', 'categoryId': serverCat['id'], 'quantity': 1,
    });

    await desktopSync();

    final local = await db.query('jewellery_items',
        where: 'name=?', whereArgs: ['Chain $tag']);
    expect(local.length, 1);
    final localCat = (await db.query('categories',
            where: 'name=?', whereArgs: ['Chains $tag']))
        .single;
    expect(local.single['categoryId'], localCat['id']);
  });

  test('5. a row the server refuses stays unsent and says why', () async {
    if (skip()) return;
    final id = await db.insert(
        'jewellery_items', {'name': '', 'quantity': 1, 'isSynced': 0});

    await desktopSync();

    final issue = transport.issues
        .firstWhere((i) => i.table == 'jewellery_items');
    expect(issue.code, 400);
    expect(issue.message, 'Item name is required');
    expect(issue.problem, SyncProblem.rejected);
    final row = (await db.query('jewellery_items', where: 'id=?', whereArgs: [id])).single;
    expect(row['isSynced'], 0, reason: 'not falsely marked synced');
    final pending = await SyncPending.read(db, RemoteSyncTransport.pushTables);
    expect(pending.byTable['jewellery_items'], 1);
    await db.delete('jewellery_items', where: 'id=?', whereArgs: [id]);
  });

  test('6. a delete made on the desktop reaches the server', () async {
    if (skip()) return;
    final repo = SyncRepository(db);
    final cat = (await db.query('categories',
            where: 'name=?', whereArgs: ['Chains $tag']))
        .single;
    // Its item has to go first (the server keeps references intact).
    final item = (await db.query('jewellery_items',
            where: 'name=?', whereArgs: ['Chain $tag']))
        .single;
    await repo.tombstoneAndDelete('jewellery_items', item['id'] as int);
    await repo.tombstoneAndDelete('categories', cat['id'] as int);

    await desktopSync();

    expect(engine.errors, isEmpty, reason: '${engine.errors}');
    final items = (await mobileGet('items'))['items'] as List;
    expect(items.where((i) => i['name'] == 'Chain $tag'), isEmpty);
    final cats = (await mobileGet('categories'))['categories'] as List;
    expect(cats.where((c) => c['name'] == 'Chains $tag'), isEmpty);
    expect(await repo.pendingTombstones('categories'), isEmpty);
  });
}
