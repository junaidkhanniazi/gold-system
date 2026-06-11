import '../core/json_parsers.dart';

class InventoryLogModel {

  final int? id;
  final int? serverId;

  final int itemId;
  final String action;

  final int quantity;
  final double weight;

  final int? referenceId;

  final String? createdOn;
  final int? userId;

  final int? isSynced;

  InventoryLogModel({
    this.id,
    this.serverId,
    required this.itemId,
    required this.action,
    this.quantity = 0,
    this.weight = 0,
    this.referenceId,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory InventoryLogModel.fromJson(Map<String, dynamic> json) {
    return InventoryLogModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      itemId: parseInt(json['itemId']),
      action: parseString(json['action']) ?? '',
      quantity: parseInt(json['quantity']),
      weight: parseDouble(json['weight']),
      referenceId: parseIntOrNull(json['referenceId']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseInt(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {

    return {
      'id': id,
      'serverId': serverId,
      'itemId': itemId,
      'action': action,
      'quantity': quantity,
      'weight': weight,
      'referenceId': referenceId,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }
}