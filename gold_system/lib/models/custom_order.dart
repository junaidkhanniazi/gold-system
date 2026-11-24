import '../core/json_parsers.dart';

class CustomOrderModel {
  final int? id;
  final int? serverId;
  final int? customerId;
  final String? designDetails;
  final double? estimatedWeight;
  final double? actualWeight;
  final double? advancePayment;
  final double? totalPrice;
  final double? discount;
  final String? deliveryDate;
  final int? karigarId;
  final String? status;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  CustomOrderModel({
    this.id,
    this.serverId,
    this.customerId,
    this.designDetails,
    this.estimatedWeight,
    this.actualWeight,
    this.advancePayment,
    this.totalPrice,
    this.discount,
    this.deliveryDate,
    this.karigarId,
    this.status,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory CustomOrderModel.fromJson(Map<String, dynamic> json) {
    return CustomOrderModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      customerId: parseIntOrNull(json['customerId']),
      designDetails: parseString(json['designDetails']),
      estimatedWeight: parseDouble(json['estimatedWeight']),
      actualWeight: parseDouble(json['actualWeight']),
      advancePayment: parseDouble(json['advancePayment']),
      totalPrice: parseDouble(json['totalPrice']),
      discount: parseDouble(json['discount']),
      deliveryDate: parseString(json['deliveryDate']),
      karigarId: parseIntOrNull(json['karigarId']),
      status: parseString(json['status']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'serverId': serverId,
    'customerId': customerId,
    'designDetails': designDetails,
    'estimatedWeight': estimatedWeight,
    'actualWeight': actualWeight,
    'advancePayment': advancePayment,
    'totalPrice': totalPrice,
    'discount': discount,
    'deliveryDate': deliveryDate,
    'karigarId': karigarId,
    'status': status,
    'createdOn': createdOn,
    'userId': userId,
    'isSynced': isSynced,
  };

  CustomOrderModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    String? designDetails,
    double? estimatedWeight,
    double? actualWeight,
    double? advancePayment,
    double? totalPrice,
    double? discount,
    String? deliveryDate,
    int? karigarId,
    String? status,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return CustomOrderModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      designDetails: designDetails ?? this.designDetails,
      estimatedWeight: estimatedWeight ?? this.estimatedWeight,
      actualWeight: actualWeight ?? this.actualWeight,
      advancePayment: advancePayment ?? this.advancePayment,
      totalPrice: totalPrice ?? this.totalPrice,
      discount: discount ?? this.discount,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      karigarId: karigarId ?? this.karigarId,
      status: status ?? this.status,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
