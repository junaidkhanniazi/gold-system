import '../core/json_parsers.dart';

class PlanModel {
  final int id;
  final String name;
  final double price;

  /// Struck-through "was" price. Null when the plan carries no discount.
  final double? compareAtPrice;
  final String type;
  final int durationDays;

  // ===== FEATURES =====
  final bool hasOnlineBackup;
  final bool hasMobileApp;
  final bool hasMultiBranch;

  /// Total branches allowed, main branch included.
  final int maxBranches;

  // ===== STATUS =====
  final bool status;
  final bool isDefault;

  PlanModel({
    required this.id,
    required this.name,
    required this.price,
    this.compareAtPrice,
    required this.type,
    required this.durationDays,
    required this.hasOnlineBackup,
    this.hasMobileApp = false,
    this.hasMultiBranch = false,
    this.maxBranches = 1,
    required this.status,
    required this.isDefault,
  });

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    return PlanModel(
      id: parseInt(json['id']),
      name: parseString(json['name']) ?? '',
      price: parseDouble(json['price']),
      compareAtPrice: json['compareAtPrice'] == null
          ? null
          : parseDouble(json['compareAtPrice']),
      type: parseString(json['type']) ?? '',
      durationDays: parseInt(json['durationDays']),
      hasOnlineBackup: parseBool(json['hasOnlineBackup']),
      hasMobileApp: parseBool(json['hasMobileApp']),
      hasMultiBranch: parseBool(json['hasMultiBranch']),
      maxBranches: json['maxBranches'] == null ? 1 : parseInt(json['maxBranches']),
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
      'compareAtPrice': compareAtPrice,
      'type': type,
      'durationDays': durationDays,
      'hasOnlineBackup': hasOnlineBackup ? 1 : 0,
      'hasMobileApp': hasMobileApp ? 1 : 0,
      'hasMultiBranch': hasMultiBranch ? 1 : 0,
      'maxBranches': maxBranches,
      'status': status ? 1 : 0,
      'isDefault': isDefault ? 1 : 0,
    };
  }

  // Optional copyWith helper (very useful later)
  PlanModel copyWith({
    int? id,
    String? name,
    double? price,
    double? compareAtPrice,
    String? type,
    int? durationDays,
    bool? hasOnlineBackup,
    bool? hasMobileApp,
    bool? hasMultiBranch,
    int? maxBranches,
    bool? status,
    bool? isDefault,
  }) {
    return PlanModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      compareAtPrice: compareAtPrice ?? this.compareAtPrice,
      type: type ?? this.type,
      durationDays: durationDays ?? this.durationDays,
      hasOnlineBackup: hasOnlineBackup ?? this.hasOnlineBackup,
      hasMobileApp: hasMobileApp ?? this.hasMobileApp,
      hasMultiBranch: hasMultiBranch ?? this.hasMultiBranch,
      maxBranches: maxBranches ?? this.maxBranches,
      status: status ?? this.status,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}