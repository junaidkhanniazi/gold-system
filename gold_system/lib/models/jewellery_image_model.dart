import '../core/json_parsers.dart';

class JewelleryImageModel {
  final int? id;
  final int? serverId;
  final int? itemId;
  final String? imagePath;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  JewelleryImageModel({
    this.id,
    this.serverId,
    this.itemId,
    this.imagePath,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory JewelleryImageModel.fromJson(Map<String, dynamic> json) {
    return JewelleryImageModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      itemId: parseIntOrNull(json['itemId']),
      imagePath: parseString(json['imagePath']),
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
      'imagePath': imagePath,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  JewelleryImageModel copyWith({
    int? id,
    int? serverId,
    int? itemId,
    String? imagePath,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return JewelleryImageModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      imagePath: imagePath ?? this.imagePath,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
