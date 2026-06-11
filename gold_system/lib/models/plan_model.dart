import '../core/json_parsers.dart';

class PlanModel {
  final int id;
  final String name;
  final double price;
  final String type;
  final int durationDays;

  // ===== FEATURES =====
  final bool hasOnlineBackup;
  final bool hasMobileApp;

  // ===== STATUS =====
  final bool status;
  final bool isDefault;

  PlanModel({
    required this.id,
    required this.name,
    required this.price,
    required this.type,
    required this.durationDays,
    required this.hasOnlineBackup,
    this.hasMobileApp = false,
    required this.status,
    required this.isDefault,
  });

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    return PlanModel(
      id: parseInt(json['id']),
      name: parseString(json['name']) ?? '',
      price: parseDouble(json['price']),
      type: parseString(json['type']) ?? '',
      durationDays: parseInt(json['durationDays']),
      hasOnlineBackup: parseBool(json['hasOnlineBackup']),
      hasMobileApp: parseBool(json['hasMobileApp']),
      status: parseBool(json['status']),
      isDefault: parseBool(json['isDefault']),
    );
  }

  // Convert model to JSON (useful for SQLite)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'type': type,
      'durationDays': durationDays,
      'hasOnlineBackup': hasOnlineBackup ? 1 : 0,
      'hasMobileApp': hasMobileApp ? 1 : 0,
      'status': status ? 1 : 0,
      'isDefault': isDefault ? 1 : 0,
    };
  }

  // Optional copyWith helper (very useful later)
  PlanModel copyWith({
    int? id,
    String? name,
    double? price,
    String? type,
    int? durationDays,
    bool? hasOnlineBackup,
    bool? hasMobileApp,
    bool? status,
    bool? isDefault,
  }) {
    return PlanModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      type: type ?? this.type,
      durationDays: durationDays ?? this.durationDays,
      hasOnlineBackup: hasOnlineBackup ?? this.hasOnlineBackup,
      hasMobileApp: hasMobileApp ?? this.hasMobileApp,
      status: status ?? this.status,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}