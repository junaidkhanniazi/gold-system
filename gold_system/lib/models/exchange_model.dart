import '../core/json_parsers.dart';

class ExchangeModel {
  final int? id;
  final int? serverId;

  /// CUSTOMER
  final int? customerId;

  /// OLD GOLD DETAILS
  final double? oldGoldWeight;
  final String? oldGoldPurity;
  final double? oldGoldRate;
  final double? oldGoldValue;

  /// NEW JEWELLERY VALUE
  final double? newItemPrice;

  /// FINAL BALANCE
  final double? balanceAmount;

  /// OPTIONAL NOTES
  final String? notes;

  /// META
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  ExchangeModel({
    this.id,
    this.serverId,
    this.customerId,
    this.oldGoldWeight,
    this.oldGoldPurity,
    this.oldGoldRate,
    this.oldGoldValue,
    this.newItemPrice,
    this.balanceAmount,
    this.notes,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory ExchangeModel.fromJson(Map<String, dynamic> json) {
    return ExchangeModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      customerId: parseIntOrNull(json['customerId']),
      oldGoldWeight: parseDouble(json['oldGoldWeight']),
      oldGoldPurity: parseString(json['oldGoldPurity']),
      oldGoldRate: parseDouble(json['oldGoldRate']),
      oldGoldValue: parseDouble(json['oldGoldValue']),
      newItemPrice: parseDouble(json['newItemPrice']),
      balanceAmount: parseDouble(json['balanceAmount']),
      notes: parseString(json['notes']),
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

      'oldGoldWeight': oldGoldWeight,
      'oldGoldPurity': oldGoldPurity,
      'oldGoldRate': oldGoldRate,
      'oldGoldValue': oldGoldValue,

      'newItemPrice': newItemPrice,
      'balanceAmount': balanceAmount,

      'notes': notes,

      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  ExchangeModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    double? oldGoldWeight,
    String? oldGoldPurity,
    double? oldGoldRate,
    double? oldGoldValue,
    double? newItemPrice,
    double? balanceAmount,
    String? notes,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return ExchangeModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,

      oldGoldWeight: oldGoldWeight ?? this.oldGoldWeight,
      oldGoldPurity: oldGoldPurity ?? this.oldGoldPurity,
      oldGoldRate: oldGoldRate ?? this.oldGoldRate,
      oldGoldValue: oldGoldValue ?? this.oldGoldValue,

      newItemPrice: newItemPrice ?? this.newItemPrice,
      balanceAmount: balanceAmount ?? this.balanceAmount,

      notes: notes ?? this.notes,

      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}