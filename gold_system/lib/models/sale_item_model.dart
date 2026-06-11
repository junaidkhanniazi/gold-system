import '../core/json_parsers.dart';

class SaleItemModel {
  final int? id;
  final int? serverId;
  final int? saleId;
  final int? itemId;

  final double? weight;
  final double? makingCharge;
  final double? stonePrice;
  final double? price;

  final int? quantity;

  final String? createdOn;
  final int? userId;
  final int? isSynced;

  SaleItemModel({
    this.id,
    this.serverId,
    this.saleId,
    this.itemId,
    this.weight,
    this.makingCharge,
    this.stonePrice,
    this.price,
    this.quantity,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory SaleItemModel.fromJson(Map<String, dynamic> json) {
    return SaleItemModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      saleId: parseIntOrNull(json['saleId']),
      itemId: parseIntOrNull(json['itemId']),
      weight: parseDouble(json['weight']),
      makingCharge: parseDouble(json['makingCharge']),
      stonePrice: parseDouble(json['stonePrice']),
      price: parseDouble(json['price']),
      quantity: parseInt(json['quantity'], fallback: 1),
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
      'itemId': itemId,
      'weight': weight,
      'makingCharge': makingCharge,
      'stonePrice': stonePrice,
      'price': price,
      'quantity': quantity,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  SaleItemModel copyWith({
    int? id,
    int? serverId,
    int? saleId,
    int? itemId,
    double? weight,
    double? makingCharge,
    double? stonePrice,
    double? price,
    int? quantity,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return SaleItemModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      saleId: saleId ?? this.saleId,
      itemId: itemId ?? this.itemId,
      weight: weight ?? this.weight,
      makingCharge: makingCharge ?? this.makingCharge,
      stonePrice: stonePrice ?? this.stonePrice,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}