import '../core/json_parsers.dart';

class ExpenseModel {
  final int? id;
  final int? serverId;
  final String? title;
  final double? amount;
  final String? category;
  final String? expenseDate;
  final String? createdOn;
  final int? userId;
  final int? isSynced;

  ExpenseModel({
    this.id,
    this.serverId,
    this.title,
    this.amount,
    this.category,
    this.expenseDate,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    return ExpenseModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      title: parseString(json['title']),
      amount: parseDouble(json['amount']),
      category: parseString(json['category']),
      expenseDate: parseString(json['expenseDate']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'title': title,
        'amount': amount,
        'category': category,
        'expenseDate': expenseDate,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
      };

  ExpenseModel copyWith({
    int? id,
    int? serverId,
    String? title,
    double? amount,
    String? category,
    String? expenseDate,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return ExpenseModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      expenseDate: expenseDate ?? this.expenseDate,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}