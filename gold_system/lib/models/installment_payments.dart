import '../core/json_parsers.dart';

class InstallmentPaymentModel {
  final int? id;
  final int? serverId;

  final int planId;

  final double amount;

  final String paymentDate;

  final String createdOn;

  final int? userId;

  final int isSynced;

  InstallmentPaymentModel({
    this.id,
    this.serverId,
    required this.planId,
    required this.amount,
    required this.paymentDate,
    required this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory InstallmentPaymentModel.fromMap(Map<String, dynamic> map) {
    return InstallmentPaymentModel(
      id: parseIntOrNull(map['id']),
      serverId: parseIntOrNull(map['serverId']),
      planId: parseInt(map['planId']),
      amount: parseDouble(map['amount']),
      paymentDate: parseString(map['paymentDate']) ?? '',
      createdOn: parseString(map['createdOn']) ?? '',
      userId: parseIntOrNull(map['userId']),
      isSynced: parseInt(map['isSynced']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'serverId': serverId,
      'planId': planId,
      'amount': amount,
      'paymentDate': paymentDate,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  InstallmentPaymentModel copyWith({
    int? id,
    int? serverId,
    int? planId,
    double? amount,
    String? paymentDate,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return InstallmentPaymentModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      planId: planId ?? this.planId,
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}