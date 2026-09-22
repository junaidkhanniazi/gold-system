import 'package:assan_jewel/core/gold_calc.dart';
import 'package:assan_jewel/models/gold_rate_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// [GoldCalc] is the arithmetic every price in the app now goes through —
/// the POS cart, old gold valuation, the receipt breakdown and the Gold
/// Lab all call into it — so its edges are pinned here rather than being
/// discovered on a customer's invoice.
void main() {
  group('purity', () {
    test('parses karat out of the stored code', () {
      expect(GoldCalc.karatOf('24k'), 24);
      expect(GoldCalc.karatOf('22K'), 22);
      expect(GoldCalc.karatOf('18k gold'), 18);
    });

    test('falls back to 24K for blank or unparseable codes', () {
      expect(GoldCalc.karatOf(null), 24);
      expect(GoldCalc.karatOf(''), 24);
      expect(GoldCalc.karatOf('yellow'), 24);
    });

    test('clamps nonsense karats into range', () {
      expect(GoldCalc.karatOf('99k'), 24);
    });

    test('fineness matches the karat fraction', () {
      expect(GoldCalc.fineness('22k'), closeTo(22 / 24, 1e-9));
    });
  });

  group('rate resolution', () {
    final rate = GoldRateModel(
      rate24k: 24000,
      rate22k: 22500,
      rate21k: 21000,
      silverRate: 300,
    );

    test('uses the stored column when the shop quotes that karat', () {
      // 22K is quoted independently, not derived — 22500, not 22000.
      expect(GoldCalc.rateForPurity(rate, '22k'), 22500);
      expect(GoldCalc.rateForPurity(rate, '21k'), 21000);
      expect(GoldCalc.rateForPurity(rate, '24k'), 24000);
    });

    test('derives karats that have no stored column', () {
      expect(GoldCalc.rateForPurity(rate, '18k'), closeTo(18000, 1e-9));
    });

    test('derives rather than pricing at zero when a column is unfilled', () {
      final partial = GoldRateModel(
        rate24k: 24000,
        rate22k: 0,
        rate21k: 0,
        silverRate: 0,
      );
      expect(GoldCalc.rateForPurity(partial, '22k'), closeTo(22000, 1e-9));
    });

    test('a null rate row prices at zero instead of throwing', () {
      expect(GoldCalc.rateForPurity(null, '22k'), 0);
    });

    test('derivedFrom24k fills the two quoted karats', () {
      final d = GoldCalc.derivedFrom24k(24000);
      expect(d.rate22k, 22000);
      expect(d.rate21k, 21000);
    });
  });

  group('weight units', () {
    test('one tola is 11.6638038 g', () {
      expect(GoldCalc.toGrams(1, 'tola'), closeTo(11.6638038, 1e-6));
    });

    test('a tola is 12 masha and 96 ratti', () {
      expect(
        GoldCalc.toGrams(12, 'masha'),
        closeTo(GoldCalc.toGrams(1, 'tola'), 1e-9),
      );
      expect(
        GoldCalc.toGrams(96, 'ratti'),
        closeTo(GoldCalc.toGrams(1, 'tola'), 1e-9),
      );
    });

    test('round-trips through fromGrams', () {
      final grams = GoldCalc.toGrams(7.5, 'ratti');
      expect(GoldCalc.fromGrams(grams, 'ratti'), closeTo(7.5, 1e-9));
    });

    test('unknown units are treated as grams rather than zeroing a value', () {
      expect(GoldCalc.toGrams(5, 'carat'), 5);
      expect(GoldCalc.toGrams(5, null), 5);
    });

    test('trimWeight drops trailing zeros but keeps precision', () {
      expect(GoldCalc.trimWeight(8.5), '8.5');
      expect(GoldCalc.trimWeight(8), '8');
      expect(GoldCalc.trimWeight(8.1235), '8.123');
    });
  });

  group('line pricing', () {
    test('polish/wastage is charged as metal on top of net weight', () {
      final line = GoldCalc.priceLine(
        netWeight: 10,
        wastageGrams: 0.5,
        ratePerGram: 1000,
        makingChargeType: 'fixed',
        makingCharge: 2000,
        stonePrice: 500,
      );
      expect(line.totalWeight, 10.5);
      expect(line.goldValue, 10500);
      expect(line.lineTotal, 10500 + 2000 + 500);
    });

    test('a per-gram making charge is applied to net weight, not total', () {
      // The regression this guards: a per-gram charge used to be added as
      // a flat amount, so a 10 g piece at Rs 300/g was billed Rs 300.
      final line = GoldCalc.priceLine(
        netWeight: 10,
        wastageGrams: 0.5,
        ratePerGram: 1000,
        makingChargeType: 'perGram',
        makingCharge: 300,
        stonePrice: 0,
      );
      expect(line.makingCharge, 3000);
      expect(line.lineTotal, 10500 + 3000);
    });

    test('quantity multiplies per-piece charges only, never the metal', () {
      // Weights are aggregates for the line, so the metal value must not
      // be multiplied again by quantity.
      final line = GoldCalc.priceLine(
        netWeight: 20, // two 10 g pieces
        wastageGrams: 1,
        ratePerGram: 1000,
        makingChargeType: 'fixed',
        makingCharge: 2000,
        stonePrice: 500,
        quantity: 2,
      );
      expect(line.goldValue, 21000);
      expect(line.makingCharge, 4000);
      expect(line.stonePrice, 1000);
      expect(line.lineTotal, 26000);
    });

    test('negative weights are floored at zero', () {
      final line = GoldCalc.priceLine(
        netWeight: -5,
        wastageGrams: -1,
        ratePerGram: 1000,
        makingChargeType: 'fixed',
        makingCharge: 0,
        stonePrice: 0,
      );
      expect(line.totalWeight, 0);
      expect(line.lineTotal, 0);
    });

    test('quantity below one is treated as one', () {
      final line = GoldCalc.priceLine(
        netWeight: 5,
        wastageGrams: 0,
        ratePerGram: 100,
        makingChargeType: 'fixed',
        makingCharge: 50,
        stonePrice: 0,
        quantity: 0,
      );
      expect(line.quantity, 1);
      expect(line.lineTotal, 550);
    });
  });

  group('density purity testing', () {
    test('Archimedes density from the two weighings', () {
      // 19.32 g in air, 18.32 g in water -> 1 cm3 displaced.
      final d = GoldCalc.densityFromWeights(
        massInAir: 19.32,
        massInWater: 18.32,
        waterDensity: 1.0,
      );
      expect(d, closeTo(19.32, 1e-9));
    });

    test('impossible readings return null rather than dividing by zero', () {
      expect(
        GoldCalc.densityFromWeights(massInAir: 10, massInWater: 10),
        isNull,
      );
      expect(
        GoldCalc.densityFromWeights(massInAir: 10, massInWater: 12),
        isNull,
      );
      expect(
        GoldCalc.densityFromWeights(massInAir: 0, massInWater: 0),
        isNull,
      );
    });

    test('pure gold density reads as 24K', () {
      expect(GoldCalc.karatFromDensity(GoldCalc.densityPureGold), 24.0);
    });

    test('the alloy density itself reads as 0K', () {
      expect(
        GoldCalc.karatFromDensity(GoldCalc.densityDefaultAlloy),
        0.0,
      );
    });

    test('karat and expected-density are inverses of each other', () {
      for (final k in [24, 22, 21, 18, 14, 10]) {
        final density = GoldCalc.densityForKarat(k);
        expect(
          GoldCalc.karatFromDensity(density),
          closeTo(k.toDouble(), 0.05),
          reason: '${k}K round-trip',
        );
      }
    });

    test('a denser-than-gold reading clamps instead of exceeding 24K', () {
      // Tungsten sits near 19.3; a reading above pure gold is a bad
      // measurement or a fake, and must not report 27K.
      expect(GoldCalc.karatFromDensity(21.0), 24.0);
    });

    test('nearest standard karat snaps to the conventional set', () {
      expect(GoldCalc.nearestStandardKarat(21.8), 22);
      expect(GoldCalc.nearestStandardKarat(17.6), 18);
      expect(GoldCalc.nearestStandardKarat(23.9), 24);
    });

    test('a heavier alloy shifts the reading, which is why it is tunable', () {
      final density = GoldCalc.densityForKarat(22);
      final asDefault = GoldCalc.karatFromDensity(density);
      final asHeavyAlloy =
          GoldCalc.karatFromDensity(density, alloyDensity: 10.5);
      expect(asDefault, closeTo(22, 0.05));
      expect(asHeavyAlloy, lessThan(asDefault));
    });

    test('reference table is ordered and inside physical bounds', () {
      final rows = GoldCalc.densityReference();
      expect(rows.first.karat, 24);
      for (final r in rows) {
        expect(r.density, lessThanOrEqualTo(GoldCalc.densityPureGold + 0.01));
        expect(r.density, greaterThan(GoldCalc.densityDefaultAlloy - 0.01));
      }
    });
  });

  group('old-gold valuation (Pakistani market)', () {
    test('matches the worked 22K example via 24K rate path', () {
      // Gross 10g, stone 0.5g, 22K, 24K@40000 → 22K rate = 36666.67
      // Net 9.5 → pure 8.7083 → value 348333 → final 313500
      final rate22 = 40000 * 22 / 24;
      final v = GoldCalc.valuateOldGold(
        grossWeightGrams: 10,
        nonGoldWeightGrams: 0.5,
        purity: '22k',
        ratePerGram: rate22,
        deductionPercent: 10,
      );
      expect(v.netWeight, closeTo(9.5, 1e-6));
      expect(v.pureGoldWeight, closeTo(9.5 * 22 / 24, 0.001));
      expect(v.goldValue, closeTo(9.5 * rate22, 1));
      expect(v.finalValue, closeTo(313500, 1));
      expect(v.deductionAmount, closeTo(v.goldValue * 0.1, 1));
    });

    test('deduction is on value, not weight', () {
      final v = GoldCalc.valuateOldGold(
        grossWeightGrams: 10,
        nonGoldWeightGrams: 0,
        purity: '24k',
        ratePerGram: 1000,
        deductionPercent: 10,
      );
      expect(v.pureGoldWeight, 10);
      expect(v.finalValue, closeTo(9000, 1e-6));
    });

    test('zero deduction leaves gold value intact', () {
      final v = GoldCalc.valuateOldGold(
        grossWeightGrams: 5,
        purity: '24k',
        ratePerGram: 2000,
        deductionPercent: 0,
      );
      expect(v.finalValue, closeTo(10000, 1e-6));
    });
  });
}
