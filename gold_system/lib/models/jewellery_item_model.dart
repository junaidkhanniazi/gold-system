import '../core/json_parsers.dart';

class JewelleryItemModel {

  final int? id;
  final int? serverId;

  final String? name;
  final int? categoryId;

  final String? metalType;   // gold / silver
  final String? purity;      // 24k / 22k / 21k

  final double grossWeight;
  final double stoneWeight;
  final double netWeight;

  final String? makingChargeType; // perGram / fixed
  final double makingCharge;

  /// Polish / wastage for this piece, in grams. Charged as metal: the
  /// sale prices gold on `netWeight + wastageGrams`.
  final double wastageGrams;

  final double stonePrice;
  final double purchasePrice;
  final double salePrice;

  final String? barcode;
  final String? tagNumber;

  final int quantity;

  final String? createdOn;

  final int? userId;
  final int? isSynced;

  JewelleryItemModel({
    this.id,
    this.serverId,
    this.name,
    this.categoryId,
    this.metalType,
    this.purity,
    this.grossWeight = 0,
    this.stoneWeight = 0,
    this.netWeight = 0,
    this.makingChargeType,
    this.makingCharge = 0,
    this.wastageGrams = 0,
    this.stonePrice = 0,
    this.purchasePrice = 0,
    this.salePrice = 0,
    this.barcode,
    this.tagNumber,
    this.quantity = 1,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory JewelleryItemModel.fromJson(Map<String, dynamic> json) {
    return JewelleryItemModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      name: parseString(json['name']),
      categoryId: parseIntOrNull(json['categoryId']),
      metalType: parseString(json['metalType']),
      purity: parseString(json['purity']),
      grossWeight: parseDouble(json['grossWeight']),
      stoneWeight: parseDouble(json['stoneWeight']),
      netWeight: parseDouble(json['netWeight']),
      makingChargeType: parseString(json['makingChargeType']),
      makingCharge: parseDouble(json['makingCharge']),
      wastageGrams: parseDouble(json['wastageGrams']),
      stonePrice: parseDouble(json['stonePrice']),
      purchasePrice: parseDouble(json['purchasePrice']),
      salePrice: parseDouble(json['salePrice']),
      barcode: parseString(json['barcode']),
      tagNumber: parseString(json['tagNumber']),
      quantity: parseInt(json['quantity'], fallback: 1),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseInt(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {

    return {

      'id': id,
      'serverId': serverId,

      'name': name,
      'categoryId': categoryId,

      'metalType': metalType,
      'purity': purity,

      'grossWeight': grossWeight,
      'stoneWeight': stoneWeight,
      'netWeight': netWeight,

      'makingChargeType': makingChargeType,
      'makingCharge': makingCharge,
      'wastageGrams': wastageGrams,

      'stonePrice': stonePrice,
      'purchasePrice': purchasePrice,
      'salePrice': salePrice,

      'barcode': barcode,
      'tagNumber': tagNumber,

      'quantity': quantity,

      'createdOn': createdOn,

      'userId': userId,
      'isSynced': isSynced,
    };
  }

  JewelleryItemModel copyWith({

    int? id,
    int? serverId,

    String? name,
    int? categoryId,

    String? metalType,
    String? purity,

    double? grossWeight,
    double? stoneWeight,
    double? netWeight,

    String? makingChargeType,
    double? makingCharge,
    double? wastageGrams,

    double? stonePrice,
    double? purchasePrice,
    double? salePrice,

    String? barcode,
    String? tagNumber,

    int? quantity,

    String? createdOn,

    int? userId,
    int? isSynced,

  }) {

    return JewelleryItemModel(

      id: id ?? this.id,
      serverId: serverId ?? this.serverId,

      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,

      metalType: metalType ?? this.metalType,
      purity: purity ?? this.purity,

      grossWeight: grossWeight ?? this.grossWeight,
      stoneWeight: stoneWeight ?? this.stoneWeight,
      netWeight: netWeight ?? this.netWeight,

      makingChargeType: makingChargeType ?? this.makingChargeType,
      makingCharge: makingCharge ?? this.makingCharge,
      wastageGrams: wastageGrams ?? this.wastageGrams,

      stonePrice: stonePrice ?? this.stonePrice,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      salePrice: salePrice ?? this.salePrice,

      barcode: barcode ?? this.barcode,
      tagNumber: tagNumber ?? this.tagNumber,

      quantity: quantity ?? this.quantity,

      createdOn: createdOn ?? this.createdOn,

      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}