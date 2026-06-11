import '../core/json_parsers.dart';

class OldGoldPurchaseModel {
  final int? id;
  final int? serverId;
  final int? customerId;
  final double? grossWeight;
  final double? stoneWeight;
  final double? netWeight;
  final double? deductionPercent;
  final double? finalWeight;
  final double? rateUsed;
  final double? totalPaid;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  OldGoldPurchaseModel({
    this.id,
    this.serverId,
    this.customerId,
    this.grossWeight,
    this.stoneWeight,
    this.netWeight,
    this.deductionPercent,
    this.finalWeight,
    this.rateUsed,
    this.totalPaid,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory OldGoldPurchaseModel.fromJson(Map<String, dynamic> json) {
    return OldGoldPurchaseModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      customerId: parseIntOrNull(json['customerId']),
      grossWeight: parseDouble(json['grossWeight']),
      stoneWeight: parseDouble(json['stoneWeight']),
      netWeight: parseDouble(json['netWeight']),
      deductionPercent: parseDouble(json['deductionPercent']),
      finalWeight: parseDouble(json['finalWeight']),
      rateUsed: parseDouble(json['rateUsed']),
      totalPaid: parseDouble(json['totalPaid']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serverId': serverId,
      'customerId': customerId,
      'grossWeight': grossWeight,
      'stoneWeight': stoneWeight,
      'netWeight': netWeight,
      'deductionPercent': deductionPercent,
      'finalWeight': finalWeight,
      'rateUsed': rateUsed,
      'totalPaid': totalPaid,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  OldGoldPurchaseModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    double? grossWeight,
    double? stoneWeight,
    double? netWeight,
    double? deductionPercent,
    double? finalWeight,
    double? rateUsed,
    double? totalPaid,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return OldGoldPurchaseModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      grossWeight: grossWeight ?? this.grossWeight,
      stoneWeight: stoneWeight ?? this.stoneWeight,
      netWeight: netWeight ?? this.netWeight,
      deductionPercent: deductionPercent ?? this.deductionPercent,
      finalWeight: finalWeight ?? this.finalWeight,
      rateUsed: rateUsed ?? this.rateUsed,
      totalPaid: totalPaid ?? this.totalPaid,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}