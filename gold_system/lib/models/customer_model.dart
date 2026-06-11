import '../core/json_parsers.dart';

class CustomerModel {
  final int? id;
  final int? serverId;

  final String name;
  final String phone;

  final String? address;
  final String? email;

  final double creditBalance;

  final String createdOn;

  final int? userId;

  final int isSynced;

  CustomerModel({
    this.id,
    this.serverId,
    required this.name,
    required this.phone,
    this.address,
    this.email,
    this.creditBalance = 0,
    required this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  /// ==============================
  /// FROM JSON (SERVER)
  /// ==============================
  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    return CustomerModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      name: parseString(json['name']) ?? '',
      phone: parseString(json['phone']) ?? '',
      address: parseString(json['address']),
      email: parseString(json['email']),
      creditBalance: parseDouble(json['creditBalance']),
      createdOn: parseString(json['createdOn']) ?? '',
      userId: parseIntOrNull(json['userId']),
      isSynced: parseInt(json['isSynced'], fallback: 1),
    );
  }

  /// ==============================
  /// FROM MAP (SQLITE)
  /// ==============================
  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      id: parseIntOrNull(map['id']),
      serverId: parseIntOrNull(map['serverId']),
      name: parseString(map['name']) ?? '',
      phone: parseString(map['phone']) ?? '',
      address: parseString(map['address']),
      email: parseString(map['email']),
      creditBalance: parseDouble(map['creditBalance']),
      createdOn: parseString(map['createdOn']) ?? '',
      userId: parseIntOrNull(map['userId']),
      isSynced: parseInt(map['isSynced']),
    );
  }

  /// ==============================
  /// TO JSON (SERVER)
  /// ==============================
  Map<String, dynamic> toJson() {
    return {
      'id': serverId ?? id,

      'name': name,
      'phone': phone,

      'address': address,
      'email': email,

      'creditBalance': creditBalance,

      'createdOn': createdOn,

      'userId': userId,
    };
  }

  /// ==============================
  /// TO MAP (SQLITE)
  /// ==============================
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'serverId': serverId,

      'name': name,
      'phone': phone,

      'address': address,
      'email': email,

      'creditBalance': creditBalance,

      'createdOn': createdOn,

      'userId': userId,

      'isSynced': isSynced,
    };
  }

  /// ==============================
  /// COPY WITH
  /// ==============================
  CustomerModel copyWith({
    int? id,
    int? serverId,

    String? name,
    String? phone,

    String? address,
    String? email,

    double? creditBalance,

    String? createdOn,

    int? userId,

    int? isSynced,
  }) {
    return CustomerModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,

      name: name ?? this.name,
      phone: phone ?? this.phone,

      address: address ?? this.address,
      email: email ?? this.email,

      creditBalance: creditBalance ?? this.creditBalance,

      createdOn: createdOn ?? this.createdOn,

      userId: userId ?? this.userId,

      isSynced: isSynced ?? this.isSynced,
    );
  }
}
