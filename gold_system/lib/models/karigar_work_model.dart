import '../core/json_parsers.dart';

class KarigarWorkModel {
  final int? id;
  final int? serverId;
  final int? karigarId;
  final double? goldIssued;
  final double? goldReturned;
  final double? loss;
  final double? makingCharge;
  final String? workType;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  KarigarWorkModel({
    this.id,
    this.serverId,
    this.karigarId,
    this.goldIssued,
    this.goldReturned,
    this.loss,
    this.makingCharge,
    this.workType,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory KarigarWorkModel.fromJson(Map<String, dynamic> json) {
    return KarigarWorkModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      karigarId: parseIntOrNull(json['karigarId']),
      goldIssued: parseDouble(json['goldIssued']),
      goldReturned: parseDouble(json['goldReturned']),
      loss: parseDouble(json['loss']),
      makingCharge: parseDouble(json['makingCharge']),
      workType: parseString(json['workType']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'karigarId': karigarId,
        'goldIssued': goldIssued,
        'goldReturned': goldReturned,
        'loss': loss,
        'makingCharge': makingCharge,
        'workType': workType,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
      };

  KarigarWorkModel copyWith({
    int? id,
    int? serverId,
    int? karigarId,
    double? goldIssued,
    double? goldReturned,
    double? loss,
    double? makingCharge,
    String? workType,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return KarigarWorkModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      karigarId: karigarId ?? this.karigarId,
      goldIssued: goldIssued ?? this.goldIssued,
      goldReturned: goldReturned ?? this.goldReturned,
      loss: loss ?? this.loss,
      makingCharge: makingCharge ?? this.makingCharge,
      workType: workType ?? this.workType,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}