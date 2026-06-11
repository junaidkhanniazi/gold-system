import '../core/json_parsers.dart';

class User {
  final int? id;
  final int? serverId;
  final int? parentId;
  final int? userId;
  final String name;
  final String username;
  final String email;
  final String password;
  final String role; // 'super-admin' | 'gold-shop-owner' | 'staff'
  final bool status;
  final DateTime createdOn;
  final int isSynced;

  User({
    this.id,
    this.serverId,
    this.parentId,
    this.userId,
    required this.name,
    required this.username,
    required this.email,
    required this.password,
    required this.role,
    this.status = true,
    required this.createdOn,
    this.isSynced = 0,
  });

  // =============================
  // TO MAP (Local DB)
  // =============================
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'serverId': serverId,
      'parentId': parentId,
      'userId': userId,
      'name': name,
      'username': username,
      'email': email,
      'password': password,
      'role': role,
      'status': status ? 1 : 0,
      'createdOn': createdOn.toIso8601String(),
      'isSynced': isSynced,
    };
  }

  // =============================
  // FROM MAP (Local DB)
  // =============================
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: parseIntOrNull(map['id']),
      serverId: parseIntOrNull(map['serverId']),
      parentId: parseIntOrNull(map['parentId']),
      userId: parseIntOrNull(map['userId']),
      name: parseString(map['name']) ?? '',
      username: parseString(map['username']) ?? '',
      email: parseString(map['email']) ?? '',
      password: parseString(map['password']) ?? '',
      role: parseString(map['role']) ?? 'staff',
      status: parseBool(map['status'], fallback: true),
      createdOn: _parseDate(map['createdOn']),
      isSynced: parseInt(map['isSynced']),
    );
  }

  static DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    try {
      return DateTime.parse(value.toString());
    } catch (_) {
      return DateTime.now();
    }
  }

  // =============================
  // JSON (Server API)
  // =============================
  Map<String, dynamic> toJson() {
    return {
      'id': serverId,
      'parentId': parentId,
      'userId': userId,
      'name': name,
      'username': username,
      'email': email,
      'password': password,
      'role': role,
      'status': status ? 1 : 0,
      'createdOn': createdOn.toIso8601String(),
    };
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      serverId: parseIntOrNull(json['id']),
      parentId: parseIntOrNull(json['parentId']),
      userId: parseIntOrNull(json['userId']),
      name: parseString(json['name']) ?? '',
      username: parseString(json['username']) ?? '',
      email: parseString(json['email']) ?? '',
      password: parseString(json['password']) ?? '',
      role: parseString(json['role']) ?? 'staff',
      status: parseBool(json['status'], fallback: true),
      createdOn: _parseDate(json['createdOn']),
    );
  }

  // =============================
  // ROLE HELPERS
  // =============================
  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'admin';
  bool get isStaff => role == 'staff';

  // =============================
  // COPY WITH
  // =============================
  User copyWith({
    int? id,
    int? serverId,
    int? parentId,
    int? userId,
    String? name,
    String? username,
    String? email,
    String? password,
    String? role,
    bool? status,
    DateTime? createdOn,
    int? isSynced,
  }) {
    return User(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      parentId: parentId ?? this.parentId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      password: password ?? this.password,
      role: role ?? this.role,
      status: status ?? this.status,
      createdOn: createdOn ?? this.createdOn,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}