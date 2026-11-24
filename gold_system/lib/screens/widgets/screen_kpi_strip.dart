import 'package:flutter/material.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';

/// One compact KPI for list-screen strips (sales history, inventory, …).
class ScreenKpi {
  const ScreenKpi({
    required this.label,
    required this.value,
    this.icon,
    this.tone,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? tone;
}

/// Horizontal strip of compact [StatCard]s under a [PageHeader].
class ScreenKpiStrip extends StatelessWidget {
  const ScreenKpiStrip({super.key, required this.items});

  final List<ScreenKpi> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.lg),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  compact: true,
                  label: items[i].label,
                  value: items[i].value,
                  icon: items[i].icon,
                  // Every card gets a top strip so the row reads as one set;
                  // a semantic tone (e.g. warning) still overrides gold.
                  tone: items[i].tone ?? DsColors.gold500,
                  mono: true,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
