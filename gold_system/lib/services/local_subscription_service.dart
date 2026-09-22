import 'package:assan_jewel/database/db_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/models/plan_model.dart';
import 'package:assan_jewel/models/subscription_model.dart';
import 'package:sqflite/sqflite.dart';

class LocalSubscriptionService {
  static final _db = DatabaseService();

  // ─────────────────────────────────────────────────────
  // SUBSCRIPTION TABLE
  // ─────────────────────────────────────────────────────

  /// SQLite mein subscription save karo (upsert)
  static Future<void> saveSubscription(SubscriptionModel model) async {
    final db = await _db.database;

    await db.insert(
      'local_subscription',
      model.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    debugPrint("✅ Subscription saved locally");
  }

  /// SQLite se current subscription load karo
  static Future<SubscriptionModel?> loadSubscription() async {
    final db = await _db.database;

    final rows = await db.query(
      'local_subscription',
      orderBy: 'id DESC',
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return SubscriptionModel.fromMap(rows.first);
  }

  /// Subscription delete karo (logout ke waqt)
  static Future<void> clearSubscription() async {
    final db = await _db.database;
    await db.delete('local_subscription');
    debugPrint("🗑️ Local subscription cleared");
  }

  // ─────────────────────────────────────────────────────
  // PLANS TABLE
  // ─────────────────────────────────────────────────────

  /// Plans SQLite mein save karo
  static Future<void> savePlans(List<PlanModel> plans) async {
    final db = await _db.database;

    final batch = db.batch();
    batch.delete('local_plans'); // Pehle purane delete karo

    for (final plan in plans) {
      batch.insert('local_plans', plan.toJson());
    }

    await batch.commit(noResult: true);
    debugPrint("✅ ${plans.length} plans saved locally");
  }

  /// SQLite se plans load karo
  static Future<List<PlanModel>> loadPlans() async {
    final db = await _db.database;

    final rows = await db.query('local_plans');

    return rows.map((e) => PlanModel.fromJson(e)).toList();
  }

  // ─────────────────────────────────────────────────────
  // EXPIRY CHECK
  // ─────────────────────────────────────────────────────

  /// Check karo ke subscription expire ho gayi hai ya nahi.
  /// End date is inclusive (matches server `/status`: today <= endDate → Active).
  static bool isExpired(SubscriptionModel subscription) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = subscription.endDate;
    final endDay = DateTime(end.year, end.month, end.day);
    return today.isAfter(endDay);
  }

  /// Kitne din bacha hai
  static int daysRemaining(SubscriptionModel subscription) {
    final now = DateTime.now();
    final diff = subscription.endDate.difference(now).inDays;
    return diff < 0 ? 0 : diff;
  }

  // ─────────────────────────────────────────────────────
  // LAST SYNC TIMESTAMP
  // ─────────────────────────────────────────────────────

  static Future<void> saveLastSyncTime() async {
    final db = await _db.database;

    await db.insert('subscription_sync_meta', {
      'key': 'last_sync',
      'value': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<DateTime?> getLastSyncTime() async {
    final db = await _db.database;

    final rows = await db.query(
      'subscription_sync_meta',
      where: 'key = ?',
      whereArgs: ['last_sync'],
    );

    if (rows.isEmpty) return null;

    return DateTime.tryParse(rows.first['value'] as String);
  }

  /// Check: kya background refresh karni chahiye?
  /// Agar 30 minute se zyada ho gaye hain tab refresh karo
  static Future<bool> shouldRefreshFromServer() async {
    final lastSync = await getLastSyncTime();
    if (lastSync == null) return true;

    final diff = DateTime.now().difference(lastSync);
    return diff.inMinutes >= 30;
  }

  /// How long the app may run offline on cached subscription data before it
  /// must re-verify with the server (anti clock-tamper grace window).
  static const int offlineGraceDays = 7;

  /// Offline anti-tamper verdict. The cached subscription can only be trusted
  /// offline when (a) we have actually synced before, (b) the device clock has
  /// NOT been rolled back to before the last server sync, and (c) we are still
  /// within the offline grace window. Any failure → caller should lock the app
  /// (read-only) until a successful online re-check (SUB-04).
  static Future<bool> offlineTrustValid() async {
    return isOfflineTrustValid(await getLastSyncTime(), DateTime.now());
  }

  /// Pure decision (unit-testable): given the last successful server sync and
  /// the current time, can the cached subscription be trusted offline?
  static bool isOfflineTrustValid(DateTime? lastSync, DateTime now) {
    if (lastSync == null) return false; // never synced → cannot trust offline
    if (now.isBefore(lastSync)) return false; // clock rolled back → tampered
    if (now.difference(lastSync).inDays > offlineGraceDays) return false; // grace expired
    return true;
  }
}