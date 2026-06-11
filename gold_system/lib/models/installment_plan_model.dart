import '../core/json_parsers.dart';

class InstallmentPlanModel {
  final int? id;
  final int? serverId;

  final int customerId;

  final double totalAmount;
  final double advancePayment;
  final double remainingAmount;

  final int months;

  final String startDate;
  final String status;

  final String createdOn;

  final int? userId;
  final int isSynced;

  InstallmentPlanModel({
    this.id,
    this.serverId,
    required this.customerId,
    required this.totalAmount,
    required this.advancePayment,
    required this.remainingAmount,
    required this.months,
    required this.startDate,
    required this.status,
    required this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory InstallmentPlanModel.fromMap(Map<String, dynamic> map) {
    return InstallmentPlanModel(
      id: parseIntOrNull(map['id']),
      serverId: parseIntOrNull(map['serverId']),
      customerId: parseInt(map['customerId']),
      totalAmount: parseDouble(map['totalAmount']),
      advancePayment: parseDouble(map['advancePayment']),
      remainingAmount: parseDouble(map['remainingAmount']),
      months: parseInt(map['months']),
      startDate: parseString(map['startDate']) ?? '',
      status: parseString(map['status']) ?? '',
      createdOn: parseString(map['createdOn']) ?? '',
      userId: parseIntOrNull(map['userId']),
      isSynced: parseInt(map['isSynced']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'serverId': serverId,
      'customerId': customerId,
      'totalAmount': totalAmount,
      'advancePayment': advancePayment,
      'remainingAmount': remainingAmount,
      'months': months,
      'startDate': startDate,
      'status': status,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  InstallmentPlanModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    double? totalAmount,
    double? advancePayment,
    double? remainingAmount,
    int? months,
    String? startDate,
    String? status,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return InstallmentPlanModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      totalAmount: totalAmount ?? this.totalAmount,
      advancePayment: advancePayment ?? this.advancePayment,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      months: months ?? this.months,
      startDate: startDate ?? this.startDate,
      status: status ?? this.status,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}