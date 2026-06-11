@Tags(['live'])
import 'dart:convert';

import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/remote_sync_transport.dart';
import 'package:assan_jewel/sync/sync_engine.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// LIVE end-to-end test of the real sync stack (SyncEngine + RemoteSyncTransport)
/// against a running backend on localhost. Skips gracefully if the backend is
/// not reachable, so it never breaks a headless `flutter test` run.
///
/// Run with the backend up:  flutter test test/sync_live_e2e_test.dart
const String baseUrl = 'http://localhost:3000/api/v1';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  test('LIVE: local create → push to server → pull populates local', () async {
    String? token;
    try {
      final resp = await http
          .post(Uri.parse('$baseUrl/auth/login'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(
                  {'login': 'owner@demo.com', 'password': 'password123'}))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) {
        markTestSkipped('login failed (${resp.statusCode}) — backend/seed?');
        return;
      }
      token = jsonDecode(resp.body)['token'] as String?;
    } catch (e) {
      markTestSkipped('backend not reachable at $baseUrl: $e');
      return;
    }
    if (token == null) {
      markTestSkipped('no token from login');
      return;
    }

    final db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await DatabaseService.buildBaseSchema(db);
          await DatabaseService.applySyncColumns(db);
        },
      ),
    );
    final repo = SyncRepository(db);
    final engine = SyncEngine(
      repo,
      RemoteSyncTransport(repo, () async => token, baseUrl: baseUrl),
    );

    // Create a local-only category and sync.
    final uuid = 'e2e-live-${DateTime.now().millisecondsSinceEpoch}';
    await db.insert('categories', {
      'uuid': uuid,
      'name': 'LiveE2E',
      'isSynced': 0,
      'isDeleted': 0,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });

    await engine.syncAll();

    // Local row pushed + acked (serverId cached, marked synced).
    final local =
        (await db.query('categories', where: 'uuid=?', whereArgs: [uuid])).first;
    expect(local['isSynced'], 1, reason: 'row pushed + acked');
    expect(local['serverId'], isNotNull, reason: 'serverId cached from server ack');

    // Server actually has it (verify via the live pull contract).
    final pull = await http.get(Uri.parse('$baseUrl/sync/pull'),
        headers: {'Authorization': 'Bearer $token'});
    final cats =
        (jsonDecode(pull.body)['tables']['categories']['upserts'] as List);
    expect(cats.any((c) => c['uuid'] == uuid), isTrue,
        reason: 'pushed category present on the server');

    // Pull populated the local DB with the server's existing rows too.
    expect((await db.query('categories')).length, greaterThan(0));

    await db.close();
  });
}
