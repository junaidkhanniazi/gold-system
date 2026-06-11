import '../core/json_parsers.dart';

class GoldRateModel {
  final int? id;
  final int? serverId;

  final double rate24k;
  final double rate22k;
  final double rate21k;
  final double silverRate;

  final String? createdOn;
  final int? userId;
  final int? isSynced;

  GoldRateModel({
    this.id,
    this.serverId,
    required this.rate24k,
    required this.rate22k,
    required this.rate21k,
    required this.silverRate,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  /// ================= FROM JSON =================
  factory GoldRateModel.fromJson(Map<String, dynamic> json) {
    return GoldRateModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      rate24k: parseDouble(json['rate24k']),
      rate22k: parseDouble(json['rate22k']),
      rate21k: parseDouble(json['rate21k']),
      silverRate: parseDouble(json['silverRate']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseInt(json['isSynced']),
    );
  }

  /// ================= TO JSON =================
  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "serverId": serverId,
      "rate24k": rate24k,
      "rate22k": rate22k,
      "rate21k": rate21k,
      "silverRate": silverRate,
      "createdOn": createdOn,
      "userId": userId,
      "isSynced": isSynced,
    };
  }

  /// ================= COPY WITH =================
  GoldRateModel copyWith({
    int? id,
    int? serverId,
    double? rate24k,
    double? rate22k,
    double? rate21k,
    double? silverRate,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return GoldRateModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      rate24k: rate24k ?? this.rate24k,
      rate22k: rate22k ?? this.rate22k,
      rate21k: rate21k ?? this.rate21k,
      silverRate: silverRate ?? this.silverRate,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
