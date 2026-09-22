// =====================================================
// subscription_model.dart
// =====================================================

import '../core/json_parsers.dart';

class SubscriptionModel {
  final int id;
  final int userId;
  final int planId;
  final String status;
  final DateTime startDate;
  final DateTime endDate;
  final String? paymentProof;

  // ===== PLAN INFO =====
  final String? planName;
  final double? price;
  final int? durationDays;

  // ===== FEATURES =====
  final bool hasOnlineBackup;
  final bool hasMobileApp;

  SubscriptionModel({
    required this.id,
    required this.userId,
    required this.planId,
    required this.status,
    required this.startDate,
    required this.endDate,
    this.paymentProof,
    this.planName,
    this.price,
    this.durationDays,
    required this.hasOnlineBackup,
    this.hasMobileApp = false,
  });

  // ─────────────────────────────────────────────────────
  // FROM JSON (API response)
  // ─────────────────────────────────────────────────────
  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      id: parseInt(json['id']),
      userId: parseInt(json['userId']),
      planId: parseInt(json['planId']),
      status: parseString(json['status']) ?? 'Inactive',
      startDate: _parseDate(json['startDate']),
      endDate: _parseDate(json['endDate']),
      paymentProof: parseString(json['paymentProof']),
      planName: parseString(json['planName']),
      price: parseDoubleOrNull(json['price']),
      durationDays: parseIntOrNull(json['durationDays']),
      hasOnlineBackup: parseBool(json['hasOnlineBackup']),
      hasMobileApp: parseBool(json['hasMobileApp']),
    );
  }

  /// Calendar day only (no time). MySQL DATE values often arrive as UTC
  /// midnights that shift one day when read with `.year/.month/.day` on the
  /// UTC instant — convert to local first so endDate matches server
  /// `today <= endDate` (Asia/Karachi) inclusive semantics.
  static DateTime _parseDate(dynamic value) {
    if (value == null) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day);
    }
    if (value is DateTime) {
      final local = value.isUtc ? value.toLocal() : value;
      return DateTime(local.year, local.month, local.day);
    }
    final s = value.toString().trim();
    // Plain YYYY-MM-DD — trust the calendar digits (no TZ shift).
    final dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (dateOnly != null) {
      return DateTime(
        int.parse(dateOnly.group(1)!),
        int.parse(dateOnly.group(2)!),
        int.parse(dateOnly.group(3)!),
      );
    }
    try {
      final parsed = DateTime.parse(s);
      final local = parsed.isUtc ? parsed.toLocal() : parsed;
      return DateTime(local.year, local.month, local.day);
    } catch (_) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day);
    }
  }

  // ─────────────────────────────────────────────────────
  // TO MAP (SQLite save)
  // ─────────────────────────────────────────────────────
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'planId': planId,
      'status': status,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'paymentProof': paymentProof,
      'planName': planName,
      'price': price,
      'durationDays': durationDays,
      'hasOnlineBackup': hasOnlineBackup ? 1 : 0,
      'hasMobileApp': hasMobileApp ? 1 : 0,
    };
  }

  // ─────────────────────────────────────────────────────
  // FROM MAP (SQLite load)
  // ─────────────────────────────────────────────────────
  factory SubscriptionModel.fromMap(Map<String, dynamic> map) {
    return SubscriptionModel(
      id: parseInt(map['id']),
      userId: parseInt(map['userId']),
      planId: parseInt(map['planId']),
      status: parseString(map['status']) ?? 'Inactive',
      startDate: _parseDate(map['startDate']),
      endDate: _parseDate(map['endDate']),
      paymentProof: parseString(map['paymentProof']),
      planName: parseString(map['planName']),
      price: parseDoubleOrNull(map['price']),
      durationDays: parseIntOrNull(map['durationDays']),
      hasOnlineBackup: parseBool(map['hasOnlineBackup']),
      hasMobileApp: parseBool(map['hasMobileApp']),
    );
  }

  // ─────────────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────────────
  bool get isActive => status.trim().toLowerCase() == 'active';

  /// End date is inclusive — still valid for the whole of [endDate]'s calendar day.
  bool get isExpired {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endDay = DateTime(endDate.year, endDate.month, endDate.day);
    return today.isAfter(endDay);
  }

  /// Paid access that should unlock the app (not pending / cancelled / expired).
  bool get isUsablePaid {
    if (isExpired) return false;
    final s = status.trim().toLowerCase();
    if (s == 'pending' ||
        s == 'inactive' ||
        s == 'expired' ||
        s == 'cancelled' ||
        s == 'canceled') {
      return false;
    }
    // Active, Grace, or any other non-denied status with a future endDate.
    return true;
  }
}
