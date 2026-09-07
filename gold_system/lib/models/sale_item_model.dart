import '../core/json_parsers.dart';

class SaleItemModel {
  final int? id;
  final int? serverId;
  final int? saleId;
  final int? itemId;

  /// Legacy single weight column, kept so existing rows and the server
  /// API keep working. New code should read [netWeight] / [totalWeight].
  final double? weight;

  final double? makingCharge;
  final double? stonePrice;
  final double? price;

  // ── Frozen pricing breakdown (DB v7) ────────────────────────────
  // Captured at sale time so a re-printed invoice always shows the rate
  // the customer actually paid, not today's rate.

  /// Purity the line was priced at, e.g. `22k`.
  final String? purity;

  /// Gold rate per gram applied to this line.
  final double? ratePerGram;

  /// Metal weight excluding stones and polish/wastage.
  final double? netWeight;

  /// Polish / wastage in grams.
  final double? wastageGrams;

  /// `netWeight + wastageGrams` — the weight gold was priced on.
  final double? totalWeight;

  /// `totalWeight × ratePerGram`.
  final double? goldValue;

  // ── Cart-only fields (never persisted) ──────────────────────────
  // The POS needs the source item's charging *rules* to re-price a line
  // when the operator changes the karat or the weight. They are derived
  // from `jewellery_items` and deliberately left out of [toJson] so the
  // SQLite insert and the REST payload keep matching their schemas.

  /// `perGram` or `fixed`, copied from the inventory item.
  final String? makingChargeType;

  /// Per-piece making charge as configured on the item (per gram when
  /// [makingChargeType] is `perGram`).
  final double unitMakingCharge;

  /// Per-piece stone price as configured on the item.
  final double unitStonePrice;

  final int? quantity;

  final String? createdOn;
  final int? userId;
  final int? isSynced;

  SaleItemModel({
    this.id,
    this.serverId,
    this.saleId,
    this.itemId,
    this.weight,
    this.makingCharge,
    this.stonePrice,
    this.price,
    this.purity,
    this.ratePerGram,
    this.netWeight,
    this.wastageGrams,
    this.totalWeight,
    this.goldValue,
    this.makingChargeType,
    this.unitMakingCharge = 0,
    this.unitStonePrice = 0,
    this.quantity,
    this.createdOn,
    this.userId,
    this.isSynced = 0,
  });

  factory SaleItemModel.fromJson(Map<String, dynamic> json) {
    return SaleItemModel(
      id: parseIntOrNull(json['id']),
      serverId: parseIntOrNull(json['serverId']),
      saleId: parseIntOrNull(json['saleId']),
      itemId: parseIntOrNull(json['itemId']),
      weight: parseDouble(json['weight']),
      makingCharge: parseDouble(json['makingCharge']),
      stonePrice: parseDouble(json['stonePrice']),
      price: parseDouble(json['price']),
      purity: parseString(json['purity']),
      ratePerGram: parseDouble(json['ratePerGram']),
      netWeight: parseDouble(json['netWeight']),
      wastageGrams: parseDouble(json['wastageGrams']),
      totalWeight: parseDouble(json['totalWeight']),
      goldValue: parseDouble(json['goldValue']),
      makingChargeType: parseString(json['makingChargeType']),
      quantity: parseInt(json['quantity'], fallback: 1),
      createdOn: parseString(json['createdOn']),
      userId: parseIntOrNull(json['userId']),
      isSynced: parseIntOrNull(json['isSynced']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'serverId': serverId,
      'saleId': saleId,
      'itemId': itemId,
      'weight': weight,
      'makingCharge': makingCharge,
      'stonePrice': stonePrice,
      'price': price,
      'purity': purity,
      'ratePerGram': ratePerGram,
      'netWeight': netWeight,
      'wastageGrams': wastageGrams,
      'totalWeight': totalWeight,
      'goldValue': goldValue,
      'quantity': quantity,
      'createdOn': createdOn,
      'userId': userId,
      'isSynced': isSynced,
    };
  }

  /// Net weight, falling back to the legacy [weight] column for rows
  /// written before DB v7.
  double get effectiveNetWeight =>
      (netWeight ?? 0) > 0 ? netWeight! : (weight ?? 0);

  /// Total (chargeable) weight, falling back to net for legacy rows.
  double get effectiveTotalWeight =>
      (totalWeight ?? 0) > 0 ? totalWeight! : effectiveNetWeight;

  SaleItemModel copyWith({
    int? id,
    int? serverId,
    int? saleId,
    int? itemId,
    double? weight,
    double? makingCharge,
    double? stonePrice,
    double? price,
    String? purity,
    double? ratePerGram,
    double? netWeight,
    double? wastageGrams,
    double? totalWeight,
    double? goldValue,
    String? makingChargeType,
    double? unitMakingCharge,
    double? unitStonePrice,
    int? quantity,
    String? createdOn,
    int? userId,
    int? isSynced,
  }) {
    return SaleItemModel(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      saleId: saleId ?? this.saleId,
      itemId: itemId ?? this.itemId,
      weight: weight ?? this.weight,
      makingCharge: makingCharge ?? this.makingCharge,
      stonePrice: stonePrice ?? this.stonePrice,
      price: price ?? this.price,
      purity: purity ?? this.purity,
      ratePerGram: ratePerGram ?? this.ratePerGram,
      netWeight: netWeight ?? this.netWeight,
      wastageGrams: wastageGrams ?? this.wastageGrams,
      totalWeight: totalWeight ?? this.totalWeight,
      goldValue: goldValue ?? this.goldValue,
      makingChargeType: makingChargeType ?? this.makingChargeType,
      unitMakingCharge: unitMakingCharge ?? this.unitMakingCharge,
      unitStonePrice: unitStonePrice ?? this.unitStonePrice,
      quantity: quantity ?? this.quantity,
      createdOn: createdOn ?? this.createdOn,
      userId: userId ?? this.userId,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}