import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/gold_rate_provider.dart';

/// Gold Lab — purity testing by density (specific gravity / hydrostatic
/// weighing), the standard non-destructive bench test for a shop that has
/// a scale but no XRF gun.
///
/// Method: weigh the piece in air, then suspended in water. The water it
/// displaces gives its volume, and mass ÷ volume gives density. Gold is
/// far denser (19.32 g/cm³) than the copper/silver it is alloyed with, so
/// density maps to a karat.
///
/// The mapping is a two-component mass-fraction mix, not a lookup:
///
///   1/ρ_mix = w/ρ_gold + (1 − w)/ρ_alloy      →      karat = 24w
///
/// The alloy density is exposed because it genuinely varies — a
/// silver-heavy yellow alloy and a nickel white-gold alloy sit far enough
/// apart to move the answer by a karat or more.
///
/// Read as an indication, never a certificate: a plated tungsten core has
/// close to gold's density, and stones or hollow sections invalidate the
/// reading outright. The screen says so rather than implying certainty.
class GoldLabScreen extends StatefulWidget {
  const GoldLabScreen({super.key});

  @override
  State<GoldLabScreen> createState() => _GoldLabScreenState();
}

class _GoldLabScreenState extends State<GoldLabScreen> {
  static final _numberFmt = NumberFormat.decimalPattern();

  final _air = TextEditingController();
  final _water = TextEditingController();
  final _alloy =
      TextEditingController(text: GoldCalc.densityDefaultAlloy.toString());
  final _waterDensity =
      TextEditingController(text: GoldCalc.densityWater.toString());

  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = context.read<GoldRateProvider>();
      await p.init();
      await p.loadRates();
    });
  }

  @override
  void dispose() {
    _air.dispose();
    _water.dispose();
    _alloy.dispose();
    _waterDensity.dispose();
    super.dispose();
  }

  void _reset() {
    _air.clear();
    _water.clear();
    _alloy.text = GoldCalc.densityDefaultAlloy.toString();
    _waterDensity.text = GoldCalc.densityWater.toString();
    setState(() {});
  }

  double get _alloyDensity {
    final v = double.tryParse(_alloy.text) ?? GoldCalc.densityDefaultAlloy;
    return v <= 0 ? GoldCalc.densityDefaultAlloy : v;
  }

  double get _rho {
    final v = double.tryParse(_waterDensity.text) ?? GoldCalc.densityWater;
    return v <= 0 ? GoldCalc.densityWater : v;
  }

  @override
  Widget build(BuildContext context) {
    final massAir = double.tryParse(_air.text) ?? 0;
    final massWater = double.tryParse(_water.text) ?? 0;

    final density = GoldCalc.densityFromWeights(
      massInAir: massAir,
      massInWater: massWater,
      waterDensity: _rho,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xs,
        DsSpacing.xs,
        DsSpacing.xs,
        DsSpacing.x3l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Gold Lab',
            subtitle: 'Estimate purity from density — weigh in air, then in water',
            padding: const EdgeInsets.only(bottom: DsSpacing.xl),
            actions: [
              AppButton.ghost(
                label: 'Reset',
                icon: Icons.refresh_rounded,
                size: AppButtonSize.sm,
                onPressed: _reset,
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              final input = _inputCard();
              final result = _ResultCard(
                density: density,
                alloyDensity: _alloyDensity,
                massInAir: massAir,
                massInWater: massWater,
              );
              if (isWide) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: input),
                      const SizedBox(width: DsSpacing.lg),
                      Expanded(flex: 3, child: result),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  input,
                  const SizedBox(height: DsSpacing.lg),
                  result,
                ],
              );
            },
          ),
          const SizedBox(height: DsSpacing.xxl),
          Section(
            title: 'Reference densities',
            child: _ReferenceTable(alloyDensity: _alloyDensity),
          ),
          Section(
            title: 'How to run the test',
            child: const _MethodCard(),
          ),
        ],
      ),
    );
  }

  Widget _inputCard() {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Measurements', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Use the same scale for both readings.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.lg),
          _field(
            controller: _air,
            label: 'Weight in air (g)',
            icon: Icons.scale_outlined,
            autofocus: true,
          ),
          const SizedBox(height: DsSpacing.md),
          _field(
            controller: _water,
            label: 'Weight suspended in water (g)',
            icon: Icons.water_drop_outlined,
          ),
          const SizedBox(height: DsSpacing.lg),
          InkWell(
            onTap: () => setState(() => _showAdvanced = !_showAdvanced),
            borderRadius: DsRadius.smR,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
              child: Row(
                children: [
                  Icon(
                    _showAdvanced
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: DsColors.textSecondary,
                  ),
                  const SizedBox(width: DsSpacing.xs),
                  Text(
                    'Calibration',
                    style: DsType.bodyStrong(color: DsColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          if (_showAdvanced) ...[
            const SizedBox(height: DsSpacing.sm),
            _field(
              controller: _alloy,
              label: 'Alloy density (g/cm³)',
              icon: Icons.science_outlined,
              helper: 'Copper/silver ≈ 8.7 · white-gold alloys run higher',
            ),
            const SizedBox(height: DsSpacing.md),
            _field(
              controller: _waterDensity,
              label: 'Water density (g/cm³)',
              icon: Icons.thermostat_outlined,
              helper: '0.9982 at 20 °C · 0.9971 at 25 °C',
            ),
          ],
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? helper,
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      onChanged: (_) => setState(() {}),
      style: DsType.body(),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        prefixIcon: Icon(icon, size: 18),
      ),
    );
  }

  static String fmtMoney(num? v) =>
      v == null ? '0' : _numberFmt.format(v.round());
}

// ══════════════════════════════════════════════════════════════════════
//  RESULT
// ══════════════════════════════════════════════════════════════════════

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.density,
    required this.alloyDensity,
    required this.massInAir,
    required this.massInWater,
  });

  final double? density;
  final double alloyDensity;
  final double massInAir;
  final double massInWater;

  @override
  Widget build(BuildContext context) {
    if (density == null) {
      return AppCard(
        variant: AppCardVariant.muted,
        padding: const EdgeInsets.all(DsSpacing.xxl),
        child: EmptyState.inline(
          icon: Icons.biotech_outlined,
          title: massInAir > 0 && massInWater >= massInAir
              ? 'Those readings are impossible'
              : 'Enter both weights',
          body: massInAir > 0 && massInWater >= massInAir
              ? 'The in-water weight must be lower than the in-air weight. '
                  'Check that the piece is fully submerged and not resting '
                  'on the beaker.'
              : 'Weigh the piece in air, then suspended in water, and the '
                  'purity estimate appears here.',
        ),
      );
    }

    final d = density!;
    final karat = GoldCalc.karatFromDensity(d, alloyDensity: alloyDensity);
    final purityPct =
        GoldCalc.goldFractionFromDensity(d, alloyDensity: alloyDensity) * 100;
    final nearest = GoldCalc.nearestStandardKarat(karat);
    final expected =
        GoldCalc.densityForKarat(nearest, alloyDensity: alloyDensity);
    final deviation = d - expected;
    final overPure = d > GoldCalc.densityPureGold;

    final rates = context.watch<GoldRateProvider>();
    // Value the piece at the karat it actually reads, not the karat it is
    // stamped: that difference is the whole reason for running the test.
    final ratePerGram = rates.effectiveRate == null
        ? 0.0
        : GoldCalc.deriveRate(rates.effectiveRate!.rate24k, nearest);
    final estimatedValue = ratePerGram * massInAir;

    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('RESULT', style: DsType.label(color: DsColors.textSecondary)),
          const SizedBox(height: DsSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                overPure ? '—' : '${karat.toStringAsFixed(1)}K',
                style: DsType.display(),
              ),
              const SizedBox(width: DsSpacing.md),
              if (!overPure)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppChip(
                    label: 'Reads as ${nearest}K',
                    tone: AppChipTone.gold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: DsSpacing.lg),
          _row('Density', '${d.toStringAsFixed(3)} g/cm³'),
          const Divider(height: DsSpacing.xl),
          _row('Volume', '${(massInAir - massInWater).toStringAsFixed(3)} cm³'),
          const Divider(height: DsSpacing.xl),
          _row(
            'Gold content',
            overPure ? '—' : '${purityPct.toStringAsFixed(1)} %',
          ),
          const Divider(height: DsSpacing.xl),
          _row(
            'Expected for ${nearest}K',
            '${expected.toStringAsFixed(3)} g/cm³',
          ),
          const Divider(height: DsSpacing.xl),
          _row(
            'Deviation',
            '${deviation >= 0 ? '+' : '−'}'
                '${deviation.abs().toStringAsFixed(3)} g/cm³',
            tone: deviation.abs() > 0.35 ? DsColors.warning : null,
          ),
          if (ratePerGram > 0) ...[
            const Divider(height: DsSpacing.xl),
            _row(
              'Metal value at ${nearest}K',
              'Rs ${_GoldLabScreenState.fmtMoney(estimatedValue)}',
              tone: DsColors.gold700,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${massInAir.toStringAsFixed(3)} g × Rs '
                '${ratePerGram.toStringAsFixed(0)}/g, derived from today’s '
                '24K rate.',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: DsSpacing.lg),
          _verdict(d, karat, nearest, deviation, overPure),
        ],
      ),
    );
  }

  Widget _verdict(
    double density,
    double karat,
    int nearest,
    double deviation,
    bool overPure,
  ) {
    final String title;
    final String body;
    final Color tone;
    final IconData icon;

    if (overPure) {
      title = 'Denser than pure gold';
      body = 'A reading above 19.32 g/cm³ cannot be a gold alloy. Either the '
          'measurement is off (trapped air bubbles, the piece touching the '
          'beaker) or the piece contains a denser metal such as tungsten or '
          'platinum. Re-weigh before drawing any conclusion.';
      tone = DsColors.danger;
      icon = Icons.error_outline_rounded;
    } else if (deviation.abs() <= 0.15) {
      title = 'Consistent with ${nearest}K';
      body = 'The density matches ${nearest}K closely. Stones, solder and '
          'hollow sections still shift the reading, so treat this as a '
          'strong indication rather than an assay.';
      tone = DsColors.success;
      icon = Icons.check_circle_outline_rounded;
    } else if (deviation.abs() <= 0.35) {
      title = 'Close to ${nearest}K';
      body = 'Within normal tolerance for a mixed alloy. If the piece is '
          'stamped ${nearest}K, this supports it; if it is stamped higher, '
          'weigh again and check the alloy density.';
      tone = DsColors.warning;
      icon = Icons.info_outline_rounded;
    } else {
      title = 'Does not match a standard karat';
      body = 'The density sits well away from any standard alloy. Common '
          'causes: stones or non-metal parts included in the weight, a '
          'hollow or filled piece, or an alloy density different from the '
          'calibration value. Re-test before buying on this number.';
      tone = DsColors.danger;
      icon = Icons.warning_amber_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .08),
        borderRadius: DsRadius.mdR,
        border: Border.all(color: tone.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: DsType.bodyStrong(color: tone)),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: DsType.small(color: DsColors.textSecondary)
                      .copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? tone}) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: DsType.body(color: DsColors.textSecondary)),
        ),
        Text(
          value,
          style: DsType.mono(size: 15, weight: FontWeight.w600)
              .copyWith(color: tone ?? DsColors.ink900),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  REFERENCE + METHOD
// ══════════════════════════════════════════════════════════════════════

class _ReferenceTable extends StatelessWidget {
  const _ReferenceTable({required this.alloyDensity});
  final double alloyDensity;

  @override
  Widget build(BuildContext context) {
    final rows = GoldCalc.densityReference(alloyDensity: alloyDensity);
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Expected density for each karat at an alloy density of '
            '${alloyDensity.toStringAsFixed(2)} g/cm³.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          Wrap(
            spacing: DsSpacing.sm,
            runSpacing: DsSpacing.sm,
            children: [
              for (final r in rows)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DsSpacing.md,
                    vertical: DsSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: DsColors.surface1,
                    borderRadius: DsRadius.smR,
                    border: Border.all(color: DsColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r.karat}K',
                        style: DsType.bodyStrong(color: DsColors.gold700),
                      ),
                      Text(
                        '${r.density.toStringAsFixed(2)} g/cm³',
                        style: DsType.mono(size: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard();

  static const _steps = <(String, String)>[
    (
      'Weigh dry',
      'Clean and dry the piece, then weigh it in air. Record to the '
          'finest resolution your scale offers — 0.01 g or better.',
    ),
    (
      'Suspend in water',
      'Hang the piece from a thin thread so it is fully submerged and '
          'touching neither the sides nor the bottom of the beaker. Tap to '
          'dislodge air bubbles; a single trapped bubble is enough to skew '
          'the karat by a full step.',
    ),
    (
      'Read again',
      'Record the weight while submerged. The difference between the two '
          'readings is the mass of water displaced, which equals the '
          "piece's volume in cm³.",
    ),
    (
      'Interpret',
      'Density = mass ÷ volume. Compare against the reference above. '
          'Stones, enamel, hollow sections and solder all shift the result, '
          'so test bare metal wherever possible.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0) const Divider(height: DsSpacing.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: DsColors.gold50,
                    borderRadius: DsRadius.smR,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${i + 1}',
                    style: DsType.smallStrong(color: DsColors.gold700),
                  ),
                ),
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_steps[i].$1, style: DsType.bodyStrong()),
                      const SizedBox(height: 2),
                      Text(
                        _steps[i].$2,
                        style: DsType.small(color: DsColors.textSecondary)
                            .copyWith(height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: DsSpacing.lg),
          Container(
            padding: const EdgeInsets.all(DsSpacing.md),
            decoration: BoxDecoration(
              color: DsColors.surface1,
              borderRadius: DsRadius.mdR,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: DsColors.textSecondary,
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: Text(
                    'Density testing is an indication, not an assay. It '
                    'cannot detect a plated tungsten core (tungsten and gold '
                    'have almost the same density), and it is unreliable on '
                    'stone-set, hollow or heavily soldered pieces. For a '
                    'purchase of consequence, confirm with acid, XRF or a '
                    'fire assay.',
                    style: DsType.small(color: DsColors.textSecondary)
                        .copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
