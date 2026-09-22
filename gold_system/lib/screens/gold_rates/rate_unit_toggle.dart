import 'package:flutter/material.dart';

import '../../core/gold_calc.dart';
import '../../design_system/tokens/tokens.dart';

/// Gram ↔ Tola toggle for gold-rate entry dialogs.
/// Rates are always **stored per gram**; this only changes how the operator
/// types and reads the numbers.
class GoldRateUnitToggle extends StatelessWidget {
  const GoldRateUnitToggle({
    super.key,
    required this.unit,
    required this.onChanged,
  });

  final String unit; // 'gram' | 'tola'
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _seg(
              label: 'Per gram',
              selected: unit == 'gram',
              onTap: () => onChanged('gram'),
            ),
          ),
          Expanded(
            child: _seg(
              label: 'Per tola',
              selected: unit == 'tola',
              onTap: () => onChanged('tola'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _seg({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? DsColors.gold100 : Colors.transparent,
      borderRadius: DsRadius.smR,
      child: InkWell(
        onTap: onTap,
        borderRadius: DsRadius.smR,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: DsType.smallStrong(
              color: selected ? DsColors.gold800 : DsColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Convert every non-empty controller value between gram ↔ tola quotes.
void convertRateControllers({
  required List<TextEditingController> controllers,
  required String fromUnit,
  required String toUnit,
}) {
  if (fromUnit == toUnit) return;
  for (final c in controllers) {
    final raw = c.text.trim();
    if (raw.isEmpty) continue;
    final v = double.tryParse(raw);
    if (v == null) continue;
    final perGram = GoldCalc.rateToPerGram(v, fromUnit);
    final shown = GoldCalc.rateFromPerGram(perGram, toUnit);
    c.text = shown == shown.roundToDouble()
        ? shown.toStringAsFixed(0)
        : shown.toStringAsFixed(2);
  }
}

String rateFieldLabel(String purity, String unit) =>
    '$purity rate (per ${unit == 'tola' ? 'tola' : 'gram'})';
