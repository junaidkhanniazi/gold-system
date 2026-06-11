import '../core/json_parsers.dart';

class PaymentModel {
  final int? id;
  final int? serverId;
  final int? saleId;
  final double? amount;
  final String? method;
  final String? paymentDate;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  PaymentModel({
    this.id,
    this.serverId,
    this.saleId,
    this.amount,
    this.method,
    this.paymentDate,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      saleId: parseIntOrNull(json['saleId']),
      amount: parseDouble(json['amount']),
      method: parseString(json['method']),
      paymentDate: parseString(json['paymentDate']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serverId': serverId,
      'saleId': saleId,
      'amount': amount,
      'method': method,
      'paymentDate': paymentDate,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  PaymentModel copyWith({
    int? id,
    int? serverId,
    int? saleId,
    double? amount,
    String? method,
    String? paymentDate,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return PaymentModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      saleId: saleId ?? this.saleId,
      amount: amount ?? this.amount,
      method: method ?? this.method,
      paymentDate: paymentDate ?? this.paymentDate,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}