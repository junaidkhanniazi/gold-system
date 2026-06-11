import '../core/json_parsers.dart';

class SaleModel {
  final int? id;
  final int? serverId;
  final String? invoiceNumber;
  final int? customerId;
  final double? totalAmount;
  final double? discount;
  final double? finalAmount;
  final String? paymentStatus;
  final String? paymentMethod;
  final double? remainingAmount;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  SaleModel({
    this.id,
    this.serverId,
    this.invoiceNumber,
    this.customerId,
    this.totalAmount,
    this.discount,
    this.finalAmount,
    this.paymentStatus,
    this.paymentMethod,
    this.createdOn,
    this.userId,
    this.remainingAmount,
    this.isSynced = 0,
  });

  factory SaleModel.fromJson(Map<String, dynamic> json) {
    return SaleModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      invoiceNumber: parseString(json['invoiceNumber']),
      customerId: parseIntOrNull(json['customerId']),
      totalAmount: parseDouble(json['totalAmount']),
      discount: parseDouble(json['discount']),
      finalAmount: parseDouble(json['finalAmount']),
      paymentStatus: parseString(json['paymentStatus']),
      paymentMethod: parseString(json['paymentMethod']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      remainingAmount: parseDouble(json['remainingAmount']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serverId': serverId,
      'invoiceNumber': invoiceNumber,
      'customerId': customerId,
      'totalAmount': totalAmount,
      'discount': discount,
      'finalAmount': finalAmount,
      'paymentStatus': paymentStatus,
      'remainingAmount': remainingAmount,
      'paymentMethod': paymentMethod,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  SaleModel copyWith({
    int? id,
    int? serverId,
    String? invoiceNumber,
    int? customerId,
    double? totalAmount,
    double? discount,
    double? finalAmount,
    String? paymentStatus,
    String? paymentMethod,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return SaleModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerId: customerId ?? this.customerId,
      totalAmount: totalAmount ?? this.totalAmount,
      discount: discount ?? this.discount,
      finalAmount: finalAmount ?? this.finalAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
