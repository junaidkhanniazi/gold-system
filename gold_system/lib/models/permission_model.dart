import '../core/json_parsers.dart';

class Permission {
  final int? id;
  final int? serverId;
  final int userId;
  final String module;

  final bool canCreate;
  final bool canRead;
  final bool canUpdate;
  final bool canDelete;

  final String createdOn;
  final int isSynced;

  Permission({
    this.id,
    this.serverId,
    required this.userId,
    required this.module,
    this.canCreate = false,
    this.canRead = true,
    this.canUpdate = false,
    this.canDelete = false,
    required this.createdOn,
    this.isSynced = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'serverId': serverId,
      'userId': userId,
      'module': module,
      'canCreate': canCreate ? 1 : 0,
      'canRead': canRead ? 1 : 0,
      'canUpdate': canUpdate ? 1 : 0,
      'canDelete': canDelete ? 1 : 0,
      'createdOn': createdOn,
      'isSynced': isSynced,
    };
  }

  factory Permission.fromMap(Map<String, dynamic> map) {
    return Permission(
      id: parseIntOrNull(map['id']),
      serverId: parseIntOrNull(map['serverId']),
      userId: parseInt(map['userId']),
      module: parseString(map['module']) ?? '',
      canCreate: parseBool(map['canCreate']),
      canRead: parseBool(map['canRead']),
      canUpdate: parseBool(map['canUpdate']),
      canDelete: parseBool(map['canDelete']),
      createdOn: parseString(map['createdOn']) ?? '',
      isSynced: parseInt(map['isSynced']),
    );
  }
}