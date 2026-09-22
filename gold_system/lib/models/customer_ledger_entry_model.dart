import '../core/json_parsers.dart';

/// One manual prior-khata / adjustment line on a customer account.
///
/// Sign convention matches [LedgerEntry]: debit = customer owes the shop,
/// credit = received / shop owes the customer. Exactly one side should be > 0.
class CustomerLedgerEntryModel {
  final int? id;
  final int? serverId;
  final int? customerId;
  final String? entryDate;
  final String? description;
  final double debit;
  final double credit;
  final String? createdOn;
  final int? userId;
  final int? isSynced;
  final String? uuid;

  CustomerLedgerEntryModel({
    this.id,
    this.serverId,
    this.customerId,
    this.entryDate,
    this.description,
    this.debit = 0,
    this.credit = 0,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
    this.uuid,
  });

  factory CustomerLedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return CustomerLedgerEntryModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId'] ?? json['id']),
      customerId: parseIntOrNull(json['customerId']),
      entryDate: parseString(json['entryDate']),
      description: parseString(json['description']),
      debit: parseDouble(json['debit']),
      credit: parseDouble(json['credit']),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']) ?? 1,
      uuid: parseString(json['uuid']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'customerId': customerId,
        'entryDate': entryDate,
        'description': description,
        'debit': debit,
        'credit': credit,
        'createdOn': createdOn,
        'userId': userId,
        'isSynced': isSynced,
        'uuid': uuid,
      };

  Map<String, dynamic> toMap() {
    final map = toJson();
    map.remove('id');
    return map;
  }

  CustomerLedgerEntryModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    String? entryDate,
    String? description,
    double? debit,
    double? credit,
    String? createdOn,
    int? userId,
    int? isSynced,
    String? uuid,
  }) {
    return CustomerLedgerEntryModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      entryDate: entryDate ?? this.entryDate,
      description: description ?? this.description,
      debit: debit ?? this.debit,
      credit: credit ?? this.credit,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
      uuid: uuid ?? this.uuid,
    );
  }

  /// Net effect on what the customer owes (positive ⇒ receivable).
  double get net => debit - credit;
}
