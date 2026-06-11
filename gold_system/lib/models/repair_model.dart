import '../core/json_parsers.dart';

class RepairModel {
  final int? id;
  final int? serverId;
  final int? customerId;
  final String? itemDescription;
  final double? weight;
  final String? problem;
  final double? charges;
  final String? deliveryDate;
  final String? status;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  RepairModel({
    this.id,
    this.serverId,
    this.customerId,
    this.itemDescription,
    this.weight,
    this.problem,
    this.charges,
    this.deliveryDate,
    this.status,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory RepairModel.fromJson(Map<String, dynamic> json) {
    return RepairModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      customerId: parseIntOrNull(json['customerId']),
      itemDescription: parseString(json['itemDescription']),
      weight: parseDouble(json['weight']),
      problem: parseString(json['problem']),
      charges: parseDouble(json['charges']),
      deliveryDate: parseString(json['deliveryDate']),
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
        'itemDescription': itemDescription,
        'weight': weight,
        'problem': problem,
        'charges': charges,
        'deliveryDate': deliveryDate,
        'status': status,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
      };

  RepairModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    String? itemDescription,
    double? weight,
    String? problem,
    double? charges,
    String? deliveryDate,
    String? status,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return RepairModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      itemDescription: itemDescription ?? this.itemDescription,
      weight: weight ?? this.weight,
      problem: problem ?? this.problem,
      charges: charges ?? this.charges,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      status: status ?? this.status,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}