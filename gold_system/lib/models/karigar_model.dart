import '../core/json_parsers.dart';

class KarigarModel {
  final int? id;
  final int? serverId;
  final String? name;
  final String? phone;
  final String? address;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  KarigarModel({
    this.id,
    this.serverId,
    this.name,
    this.phone,
    this.address,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory KarigarModel.fromJson(Map<String, dynamic> json) {
    return KarigarModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      name: parseString(json['name']),
      phone: parseString(json['phone']),
      address: parseString(json['address']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'name': name,
        'phone': phone,
        'address': address,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
      };

  KarigarModel copyWith({
    int? id,
    int? serverId,
    String? name,
    String? phone,
    String? address,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return KarigarModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}