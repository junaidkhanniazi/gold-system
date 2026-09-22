import '../core/json_parsers.dart';

class OldGoldPurchaseModel {
  final int? id;
  final int? serverId;
  final int? customerId;
  final double? grossWeight;
  final double? stoneWeight;
  final double? netWeight;
  final double? deductionPercent;
  final double? finalWeight;
  final double? rateUsed;

  /// Karat the piece was valued at, e.g. `21k`. Drives the rate applied.
  final String? purity;

  /// Unit the operator typed the weights in (`gram`/`tola`/`masha`/`ratti`).
  /// Weights are always *stored* in grams; this is only how they were entered.
  final String? weightUnit;

  /// Agreed payout the shop owes for this metal (editable; like sale finalAmount).
  final double? totalPaid;

  /// Cash actually handed to the customer at save time (like a sale payment).
  final double? amountPaid;

  /// `totalPaid − amountPaid` (shop still owes). Never negative.
  final double? remainingAmount;

  /// `paid` | `partial` | `unpaid` — mirrors sale paymentStatus.
  final String? paymentStatus;

  final String? createdOn;
  final int? userId;
  final int? isSynced;

  OldGoldPurchaseModel({
    this.id,
    this.serverId,
    this.customerId,
    this.grossWeight,
    this.stoneWeight,
    this.netWeight,
    this.deductionPercent,
    this.finalWeight,
    this.rateUsed,
    this.purity,
    this.weightUnit,
    this.totalPaid,
    this.amountPaid,
    this.remainingAmount,
    this.paymentStatus,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  /// Derive settlement fields from due + cash paid (same rules as a sale).
  static ({double amountPaid, double remaining, String status}) settle({
    required double totalDue,
    required double paidNow,
  }) {
    final due = totalDue < 0 ? 0.0 : totalDue;
    final paid = paidNow < 0 ? 0.0 : (paidNow > due ? due : paidNow);
    final remaining = due - paid;
    final String status;
    if (due <= 0 || remaining <= 0) {
      status = 'paid';
    } else if (paid <= 0) {
      status = 'unpaid';
    } else {
      status = 'partial';
    }
    return (amountPaid: paid, remaining: remaining, status: status);
  }

  factory OldGoldPurchaseModel.fromJson(Map<String, dynamic> json) {
    final total = parseDouble(json['totalPaid']);
    final paidRaw = json.containsKey('amountPaid')
        ? parseDouble(json['amountPaid'])
        : null;
    // Legacy rows: only totalPaid existed and meant the full obligation with
    // no separate cash-out — treat as unpaid payable (amountPaid = 0) so the
    // ledger stays "shop owes customer" like before.
    final paid = paidRaw ?? 0.0;
    final settled = settle(totalDue: total, paidNow: paid);
    final remaining = json.containsKey('remainingAmount')
        ? parseDouble(json['remainingAmount'])
        : settled.remaining;
    final status = parseString(json['paymentStatus']) ?? settled.status;

    return OldGoldPurchaseModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      customerId: parseIntOrNull(json['customerId']),
      grossWeight: parseDouble(json['grossWeight']),
      stoneWeight: parseDouble(json['stoneWeight']),
      netWeight: parseDouble(json['netWeight']),
      deductionPercent: parseDouble(json['deductionPercent']),
      finalWeight: parseDouble(json['finalWeight']),
      rateUsed: parseDouble(json['rateUsed']),
      purity: parseString(json['purity']),
      weightUnit: parseString(json['weightUnit']),
      totalPaid: total,
      amountPaid: paid,
      remainingAmount: remaining,
      paymentStatus: status,
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serverId': serverId,
      'customerId': customerId,
      'grossWeight': grossWeight,
      'stoneWeight': stoneWeight,
      'netWeight': netWeight,
      'deductionPercent': deductionPercent,
      'finalWeight': finalWeight,
      'rateUsed': rateUsed,
      'purity': purity,
      'weightUnit': weightUnit,
      'totalPaid': totalPaid,
      'amountPaid': amountPaid,
      'remainingAmount': remainingAmount,
      'paymentStatus': paymentStatus,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  OldGoldPurchaseModel copyWith({
    int? id,
    int? serverId,
    int? customerId,
    double? grossWeight,
    double? stoneWeight,
    double? netWeight,
    double? deductionPercent,
    double? finalWeight,
    double? rateUsed,
    String? purity,
    String? weightUnit,
    double? totalPaid,
    double? amountPaid,
    double? remainingAmount,
    String? paymentStatus,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return OldGoldPurchaseModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      customerId: customerId ?? this.customerId,
      grossWeight: grossWeight ?? this.grossWeight,
      stoneWeight: stoneWeight ?? this.stoneWeight,
      netWeight: netWeight ?? this.netWeight,
      deductionPercent: deductionPercent ?? this.deductionPercent,
      finalWeight: finalWeight ?? this.finalWeight,
      rateUsed: rateUsed ?? this.rateUsed,
      purity: purity ?? this.purity,
      weightUnit: weightUnit ?? this.weightUnit,
      totalPaid: totalPaid ?? this.totalPaid,
      amountPaid: amountPaid ?? this.amountPaid,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
