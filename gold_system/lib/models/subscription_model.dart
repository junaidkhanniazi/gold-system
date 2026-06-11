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

  static DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    final s = value.toString();
    try {
      return DateTime.parse(s);
    } catch (_) {
      return DateTime.now();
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
  bool get isActive => status == "Active";
  bool get isExpired => DateTime.now().isAfter(endDate);
}
