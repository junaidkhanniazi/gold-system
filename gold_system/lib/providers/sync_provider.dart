import 'dart:io';

import 'package:flutter/material.dart';
import 'package:assan_jewel/core/api_constants.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/services/server_side_services/remote_sync_service.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

class SyncProvider extends ChangeNotifier {
  bool _isSyncing = false;
  String? _error;

  bool get isSyncing => _isSyncing;
  String? get error => _error;

  /// ================= FULL SYNC =================
  Future<void> performFullSync(String token) async {
    /// MOBILE PE SYNC NAHI
    if (!PlatformHelper.isDesktop) {
      debugPrint("⚠️ Full sync is desktop only — skipping on mobile");
      return;
    }

    try {
      _isSyncing = true;
      notifyListeners();

      final response = await RemoteSyncService.fullSync(token);

      if (response['success'] != true) {
        throw Exception("Sync failed");
      }

      final users = response['users'];
      final data = response['data'];

      await _bulkInsert(users, data);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("last_sync_time", DateTime.now().toIso8601String());

      debugPrint("✅ JEWELLERY FULL SYNC COMPLETED");
    } catch (e) {
      _error = e.toString();
      debugPrint("SYNC ERROR: $_error");
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// ================= BULK INSERT / UPDATE =================
  Future<void> _bulkInsert(
    List<dynamic> users,
    Map<String, dynamic> data,
  ) async {
    /// DESKTOP ONLY
    if (!PlatformHelper.isDesktop) return;

    final db = await DatabaseService().database;

    await db.transaction((txn) async {
      Future<void> upsertList(
        String table,
        List<dynamic>? list, {
        String? imageColumn,
      }) async {
        if (list == null) return;

        final tableInfo = await txn.rawQuery("PRAGMA table_info($table)");
        final localColumns = tableInfo.map((e) => e['name']).toSet();

        for (var item in list) {
          Map<String, dynamic> map = Map<String, dynamic>.from(item);

          map.remove('ownerId');
          map.remove('subUserId');

          if (map.containsKey('id')) {
            map['serverId'] = map['id'];
            map.remove('id');
          }

          if (imageColumn != null &&
              map.containsKey(imageColumn) &&
              map[imageColumn] != null &&
              map[imageColumn].toString().isNotEmpty) {
            final localPath = await _downloadAndSaveImage(
              map[imageColumn],
              table,
            );
            map[imageColumn] = localPath;
          }

          map.removeWhere((key, value) => !localColumns.contains(key));
          map['isSynced'] = 1;

          final serverId = map['serverId'];

          if (serverId != null) {
            final existing = await txn.query(
              table,
              where: 'serverId = ?',
              whereArgs: [serverId],
              limit: 1,
            );

            if (existing.isNotEmpty) {
              await txn.update(
                table,
                map,
                where: 'serverId = ?',
                whereArgs: [serverId],
              );
            } else {
              await txn.insert(
                table,
                map,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          } else {
            await txn.insert(
              table,
              map,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }

      await upsertList('users', users);
      await upsertList('categories', data['categories']);
      await upsertList('customers', data['customers']);
      await upsertList('suppliers', data['suppliers']);
      await upsertList('jewellery_items', data['jewellery_items']);
      await upsertList(
        'jewellery_images',
        data['jewellery_images'],
        imageColumn: 'imagePath',
      );
      await upsertList('gold_rates', data['gold_rates']);
      await upsertList('sales', data['sales']);
      await upsertList('sale_items', data['sale_items']);
      await upsertList('payments', data['payments']);
      await upsertList('old_gold_purchases', data['old_gold_purchases']);
      await upsertList('exchanges', data['exchanges']);
      await upsertList('repairs', data['repairs']);
      await upsertList('custom_orders', data['custom_orders']);
      await upsertList('karigars', data['karigars']);
      await upsertList('karigar_work', data['karigar_work']);
      await upsertList('expenses', data['expenses']);
      await upsertList('installment_plans', data['installment_plans']);
      await upsertList('installment_payments', data['installment_payments']);
      await upsertList('inventory_logs', data['inventory_logs']);
      await upsertList('settings', data['settings']);
      await upsertList('permissions', data['permissions']);
    });
  }

  /// ================= IMAGE DOWNLOAD =================
  Future<String> _downloadAndSaveImage(String serverPath, String table) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory("${directory.path}/images/$table");

      if (!imagesDir.existsSync()) {
        imagesDir.createSync(recursive: true);
      }

      final fileName = serverPath.split('/').last;
      final localPath = "${imagesDir.path}/$fileName";

      if (File(localPath).existsSync()) return localPath;

      final fullUrl = "${ApiConstants.baseImageUrl}$serverPath";
      final response = await http.get(Uri.parse(fullUrl));

      if (response.statusCode == 200) {
        await File(localPath).writeAsBytes(response.bodyBytes);
        return localPath;
      }

      return serverPath;
    } catch (e) {
      debugPrint("IMAGE DOWNLOAD ERROR: $e");
      return serverPath;
    }
  }

  /// ================= DEBUG COUNTS (Desktop Only) =================
  Future<void> printTableCounts() async {
    if (!PlatformHelper.isDesktop) return;

    final db = await DatabaseService().database;

    Future<void> count(String table) async {
      final result = await db.rawQuery('SELECT COUNT(*) as count FROM $table');
      debugPrint("📦 $table → ${Sqflite.firstIntValue(result) ?? 0} rows");
    }

    await count('users');
    await count('categories');
    await count('customers');
    await count('suppliers');
    await count('jewellery_items');
    await count('jewellery_images');
    await count('gold_rates');
    await count('sales');
    await count('sale_items');
    await count('payments');
    await count('old_gold_purchases');
    await count('exchanges');
    await count('repairs');
    await count('custom_orders');
    await count('karigars');
    await count('karigar_work');
    await count('expenses');
    await count('installment_plans');
    await count('installment_payments');
    await count('inventory_logs');
    await count('settings');
    await count('permissions');
  }

  /// ================= DATABASE EMPTY (Desktop Only) =================
  Future<bool> isDatabaseEmpty() async {
    if (!PlatformHelper.isDesktop) return false;

    final db = await DatabaseService().database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) as count FROM jewellery_items",
    );
    return (Sqflite.firstIntValue(result) ?? 0) == 0;
  }

  /// ================= INCREMENTAL SYNC (Desktop Only) =================
  Future<void> performIncrementalSync(String token) async {
    if (!PlatformHelper.isDesktop) {
      debugPrint("⚠️ Incremental sync is desktop only — skipping on mobile");
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSync =
          prefs.getString("last_sync_time") ?? "2000-01-01T00:00:00.000Z";

      final response = await RemoteSyncService.incrementalSync(token, lastSync);
      if (response['success'] != true) return;

      await _bulkInsert([], response['data']);

      await prefs.setString(
        "last_sync_time",
        response['serverTime'].toString(),
      );

      debugPrint("✅ INCREMENTAL SYNC COMPLETE");
    } catch (e) {
      debugPrint("Incremental Sync Error: $e");
    }
  }
}
