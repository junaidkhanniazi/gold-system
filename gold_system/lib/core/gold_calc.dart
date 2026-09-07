import 'dart:math' as math;

import '../models/gold_rate_model.dart';

/// Single source of truth for every gold/weight number the app derives.
///
/// Before this existed each screen re-implemented its own "rate × weight"
/// arithmetic (the POS multiplied a flat making charge, old-gold asked the
/// operator to type the rate by hand, the receipt had no breakdown at all).
/// Everything now funnels through here so a rate change on the dashboard is
/// reflected identically in the POS, old gold, exchange and the receipt.
class GoldCalc {
  GoldCalc._();

  // ── Purity ────────────────────────────────────────────────────────

  /// Purity codes the app persists on items / sale lines. Order matters:
  /// it drives dropdown order everywhere.
  static const List<String> purityCodes = ['24k', '22k', '21k', '18k'];

  /// The POS opens on 24K per the shop's request; operators can switch.
  static const String defaultPurity = '24k';

  /// Karat value for a purity code. Unknown/blank codes fall back to 24.
  static int karatOf(String? purity) {
    final match = RegExp(r'(\d+)').firstMatch((purity ?? '').trim());
    if (match == null) return 24;
    final k = int.tryParse(match.group(1)!) ?? 24;
    return k.clamp(1, 24);
  }

  /// Human label, e.g. `22K`.
  static String purityLabel(String? purity) => '${karatOf(purity)}K';

  /// Fraction of pure gold in a karat value (22K → 0.9166…).
  static double fineness(String? purity) => karatOf(purity) / 24.0;

  // ── Rates ─────────────────────────────────────────────────────────

  /// Per-gram rate for [purity] from a stored [rate] row.
  ///
  /// 24K / 22K / 21K have dedicated columns because shops quote them
  /// independently (they are not always exactly proportional). Anything
  /// else — 18K, 14K, a custom karat — is derived from the 24K rate.
  /// A missing/zero stored column also falls back to the derived value so
  /// a half-filled rate row never prices an item at zero.
  static double rateForPurity(GoldRateModel? rate, String? purity) {
    if (rate == null) return 0;
    final k = karatOf(purity);
    final stored = switch (k) {
      24 => rate.rate24k,
      22 => rate.rate22k,
      21 => rate.rate21k,
      _ => 0.0,
    };
    if (stored > 0) return stored;
    return deriveRate(rate.rate24k, k);
  }

  /// Straight-line derivation of a karat rate from the 24K rate.
  static double deriveRate(double rate24k, int karat) {
    if (rate24k <= 0) return 0;
    return rate24k * (karat.clamp(1, 24) / 24.0);
  }

  /// Fills 22K / 21K from a freshly entered 24K rate. Used by the
  /// dashboard's quick-update card and the Gold Rates screen so an
  /// operator normally types one number. Both stay editable.
  static ({double rate22k, double rate21k}) derivedFrom24k(double rate24k) => (
        rate22k: _round2(deriveRate(rate24k, 22)),
        rate21k: _round2(deriveRate(rate24k, 21)),
      );

  // ── Weight units ──────────────────────────────────────────────────

  /// Traditional sub-continental weights, expressed in grams.
  /// 1 tola = 11.6638038 g = 12 masha = 96 ratti.
  static const double gramsPerTola = 11.6638038;
  static const double gramsPerMasha = gramsPerTola / 12;
  static const double gramsPerRatti = gramsPerTola / 96;

  static const Map<String, double> weightUnits = {
    'gram': 1.0,
    'tola': gramsPerTola,
    'masha': gramsPerMasha,
    'ratti': gramsPerRatti,
  };

  static const Map<String, String> weightUnitLabels = {
    'gram': 'Gram (g)',
    'tola': 'Tola',
    'masha': 'Masha',
    'ratti': 'Ratti',
  };

  /// Converts [value] expressed in [unit] into grams.
  static double toGrams(double value, String? unit) =>
      value * (weightUnits[unit ?? 'gram'] ?? 1.0);

  /// Converts [grams] into [unit].
  static double fromGrams(double grams, String? unit) {
    final factor = weightUnits[unit ?? 'gram'] ?? 1.0;
    if (factor == 0) return grams;
    return grams / factor;
  }

  /// `12.500 g (1.072 tola)` — used in ledgers and receipts so the
  /// operator sees both the entered unit and the grams actually stored.
  static String describeWeight(double grams, String? unit) {
    final g = '${trimWeight(grams)} g';
    if (unit == null || unit == 'gram') return g;
    return '$g (${trimWeight(fromGrams(grams, unit))} $unit)';
  }

  /// Weight formatted to 3 decimals with trailing zeros removed.
  static String trimWeight(double v) {
    var s = v.toStringAsFixed(3);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
    }
    return s.isEmpty ? '0' : s;
  }

  // ── Item pricing ──────────────────────────────────────────────────

  /// Priced breakdown of one cart / sale line. Kept as a value type so the
  /// POS cart, the persisted `sale_items` row and the receipt all show
  /// identical numbers instead of each recomputing them.
  ///
  /// [netWeight] and [wastageGrams] are **aggregates** for the line — when
  /// two of the same piece are on one line, pass the combined weights and
  /// `quantity: 2`. Quantity only multiplies the charges that are per
  /// *piece* rather than per gram:
  ///
  /// * `totalWeight = netWeight + wastageGrams` — polish/wastage is
  ///   chargeable metal, so gold is priced on it.
  /// * A `perGram` making charge is applied to net weight (that is how
  ///   karigar labour is quoted); a `fixed` one is per piece × quantity.
  /// * Stone price is per piece × quantity.
  static PricedLine priceLine({
    required double netWeight,
    required double wastageGrams,
    required double ratePerGram,
    required String? makingChargeType,
    required double makingCharge,
    required double stonePrice,
    int quantity = 1,
  }) {
    final qty = quantity < 1 ? 1 : quantity;
    final net = math.max(0.0, netWeight);
    final wastage = math.max(0.0, wastageGrams);
    final totalWeight = net + wastage;
    final goldValue = totalWeight * ratePerGram;
    final making = (makingChargeType == 'fixed')
        ? makingCharge * qty
        : makingCharge * net;
    final stone = stonePrice * qty;

    return PricedLine(
      netWeight: net,
      wastageGrams: wastage,
      totalWeight: totalWeight,
      ratePerGram: ratePerGram,
      goldValue: goldValue,
      makingCharge: making,
      stonePrice: stone,
      quantity: qty,
      lineTotal: goldValue + making + stone,
    );
  }

  // ── Density-based purity testing (Gold Lab) ───────────────────────

  /// Density of pure gold at room temperature, g/cm³.
  static const double densityPureGold = 19.32;

  /// Density of a typical copper/silver karat alloy, g/cm³. Exposed as a
  /// parameter because white-gold and heavily-silvered alloys differ.
  static const double densityDefaultAlloy = 8.7;

  /// Density of water at ~20 °C, g/cm³.
  static const double densityWater = 0.9982;

  /// Archimedes: ρ = m_air / (m_air − m_water) × ρ_water.
  ///
  /// Returns `null` when the readings are impossible (equal or inverted
  /// masses) rather than dividing by zero.
  static double? densityFromWeights({
    required double massInAir,
    required double massInWater,
    double waterDensity = densityWater,
  }) {
    if (massInAir <= 0) return null;
    final displaced = massInAir - massInWater;
    if (displaced <= 0) return null;
    return massInAir / displaced * waterDensity;
  }

  /// Mass fraction of fine gold implied by a measured [density], modelling
  /// the piece as a two-component mix of pure gold and one alloy:
  ///
  ///   1/ρ_mix = w/ρ_gold + (1 − w)/ρ_alloy
  ///
  /// solved for the gold mass fraction `w`. Clamped to 0‥1 — a reading
  /// above 19.32 means the sample is denser than pure gold (platinum,
  /// tungsten core, or a bad measurement), which the caller flags.
  static double goldFractionFromDensity(
    double density, {
    double alloyDensity = densityDefaultAlloy,
  }) {
    if (density <= 0 || alloyDensity <= 0) return 0;
    if (alloyDensity == densityPureGold) return 1;
    final invMix = 1 / density;
    final invAlloy = 1 / alloyDensity;
    final invGold = 1 / densityPureGold;
    final w = (invAlloy - invMix) / (invAlloy - invGold);
    return w.clamp(0.0, 1.0);
  }

  /// Karat implied by a measured density (0‥24, one decimal).
  static double karatFromDensity(
    double density, {
    double alloyDensity = densityDefaultAlloy,
  }) {
    final w = goldFractionFromDensity(density, alloyDensity: alloyDensity);
    return _round1(w * 24);
  }

  /// Nearest standard karat to a measured [karat], for the headline
  /// verdict ("reads as 22K").
  static int nearestStandardKarat(double karat) {
    const standards = [24, 22, 21, 18, 14, 10, 9];
    var best = standards.first;
    var bestDelta = double.infinity;
    for (final s in standards) {
      final d = (karat - s).abs();
      if (d < bestDelta) {
        bestDelta = d;
        best = s;
      }
    }
    return best;
  }

  /// Reference densities for the standard karats, shown next to the
  /// result so the operator can sanity-check the reading by eye.
  static List<({int karat, double density})> densityReference({
    double alloyDensity = densityDefaultAlloy,
  }) {
    const standards = [24, 22, 21, 18, 14, 10, 9];
    return [
      for (final k in standards)
        (karat: k, density: _round2(densityForKarat(k, alloyDensity: alloyDensity))),
    ];
  }

  /// Inverse of [goldFractionFromDensity]: expected density of a piece of
  /// the given [karat].
  static double densityForKarat(
    int karat, {
    double alloyDensity = densityDefaultAlloy,
  }) {
    final w = (karat.clamp(0, 24)) / 24.0;
    final inv = w / densityPureGold + (1 - w) / alloyDensity;
    if (inv <= 0) return 0;
    return 1 / inv;
  }

  static double _round1(double v) => (v * 10).roundToDouble() / 10;
  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}

/// Fully broken-down price for one sale/quote line.
class PricedLine {
  const PricedLine({
    required this.netWeight,
    required this.wastageGrams,
    required this.totalWeight,
    required this.ratePerGram,
    required this.goldValue,
    required this.makingCharge,
    required this.stonePrice,
    required this.quantity,
    required this.lineTotal,
  });

  /// Weight of metal excluding stones and polish/wastage.
  final double netWeight;

  /// Polish / wastage in grams, charged as metal.
  final double wastageGrams;

  /// `netWeight + wastageGrams` — the weight gold is priced on.
  final double totalWeight;

  /// Rate applied, per gram, for the line's purity.
  final double ratePerGram;

  /// `totalWeight × ratePerGram`.
  final double goldValue;

  /// Resolved making charge in currency for the whole line (already
  /// expanded from per-gram / multiplied by quantity for fixed).
  final double makingCharge;

  /// Stone price for the whole line (per piece × quantity).
  final double stonePrice;

  final int quantity;

  /// `goldValue + makingCharge + stonePrice`.
  final double lineTotal;
}
