import '../core/json_parsers.dart';

class CategoryModel {

  final int? id;
  final int? serverId;
  final String name;
  final String description;
  final String? createdOn;
  final int? userId;
  final int isSynced;

  CategoryModel({
    this.id,
    this.serverId,
    this.name = "",
    this.description = "",
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  /// ================= FROM JSON =================
  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      name: parseString(json['name']) ?? '',
      description: parseString(json['description']) ?? '',
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseInt(json['isSynced']),
    );
  }

  /// ================= TO JSON =================
  Map<String, dynamic> toJson() {

    return {
      'id': id,
      'serverId': serverId,
      'name': name,
      'description': description,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };

  }

  /// ================= COPY WITH =================
  CategoryModel copyWith({
    int? id,
    int? serverId,
    String? name,
    String? description,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {

    return CategoryModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      description: description ?? this.description,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );

  }

}