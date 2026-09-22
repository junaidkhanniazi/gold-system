import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../gold_rates/rate_unit_toggle.dart';
import '../widgets/permission_guard.dart';

/// Dashboard rate desk.
///
/// This is the first thing the shop looks at each morning, so it took the
/// place of the old full-width "Start a new sale" hero: today's rate is
/// what the whole system prices off, and it was previously three clicks
/// away on the Gold Rates screen.
///
/// Shows today's rate against yesterday's (with the movement), and updates
/// today's rate in place. Entering the 24K rate derives 22K and 21K, both
/// of which stay editable for shops that quote them independently.
class GoldRateDeskCard extends StatelessWidget {
  const GoldRateDeskCard({super.key, required this.dashboard});

  final DashboardProvider dashboard;

  static final _numberFmt = NumberFormat.decimalPattern();
  static final _dayFmt = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final viewingToday = dashboard.isViewingToday;
    final hasRate = dashboard.hasTodayRate;
    final prev = dashboard.previousRate;
    final change = _change(dashboard);
    final dayLabel = _dayFmt.format(dashboard.selectedDate);

    return AppCard(
      variant: AppCardVariant.inverted,
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      viewingToday
                          ? (hasRate ? "TODAY'S GOLD RATE" : 'GOLD RATE')
                          : 'GOLD RATE · ${dayLabel.toUpperCase()}',
                      style: DsType.label(color: DsColors.gold400),
                    ),
                    const SizedBox(height: DsSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _fmt(dashboard.goldRate24k),
                          style: DsType.display(color: DsColors.onInkHigh),
                        ),
                        const SizedBox(width: DsSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '/g · 24K',
                            style: DsType.body(color: DsColors.onInkMedium),
                          ),
                        ),
                        if (change != null) ...[
                          const SizedBox(width: DsSpacing.md),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: _ChangePill(change: change),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: DsSpacing.xs),
                    Text(
                      !hasRate
                          ? (viewingToday
                              ? (prev == null
                                  ? 'No rate recorded yet — set one to start pricing.'
                                  : "Today's rate is not set. Still pricing at the "
                                      '${_dayFmt.format(dashboard.previousRateDate!)} rate.')
                              : 'No gold rate was recorded on $dayLabel.')
                          : viewingToday
                              ? 'Applied automatically across POS, old gold and exchange.'
                              : 'Rate as recorded on $dayLabel.',
                      style: DsType.body(
                        color: hasRate || !viewingToday
                            ? DsColors.onInkMedium
                            : DsColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              if (viewingToday) ...[
                const SizedBox(width: DsSpacing.lg),
                PermissionGuard(
                  module: 'Inventory',
                  action: PermissionAction.create,
                  child: AppButton.primary(
                    label: hasRate ? "Update today's rate" : "Set today's rate",
                    icon: Icons.edit_rounded,
                    onPressed: () => UpdateGoldRateDialog.show(context),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: DsSpacing.xl),
          const Divider(height: 1, color: DsColors.onInkDivider),
          const SizedBox(height: DsSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RateColumn(
                  title: viewingToday
                      ? (hasRate ? 'Today' : 'Current')
                      : dayLabel,
                  rows: [
                    ('22K', dashboard.goldRate22k),
                    ('21K', dashboard.goldRate21k),
                    ('Silver', dashboard.silverRate),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 74,
                margin: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
                color: DsColors.onInkDivider,
              ),
              Expanded(
                child: prev == null
                    ? _EmptyYesterday(
                        message: viewingToday
                            ? null
                            : 'No earlier rate before $dayLabel.',
                      )
                    : _RateColumn(
                        title: dashboard.previousRateDate == null
                            ? 'Previous'
                            : 'Previous · '
                                '${_dayFmt.format(dashboard.previousRateDate!)}',
                        muted: true,
                        rows: [
                          ('24K', prev.rate24k),
                          ('22K', prev.rate22k),
                          ('21K', prev.rate21k),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double? _change(DashboardProvider d) {
    final prev = d.previousRate?.rate24k ?? 0;
    if (prev <= 0 || d.goldRate24k <= 0) return null;
    return d.goldRate24k - prev;
  }

  static String _fmt(num? v) =>
      v == null ? '0' : _numberFmt.format(v.round());
}

class _ChangePill extends StatelessWidget {
  const _ChangePill({required this.change});
  final double change;

  @override
  Widget build(BuildContext context) {
    final flat = change.abs() < 0.5;
    final up = change > 0;
    final color = flat
        ? DsColors.onInkMedium
        : up
            ? DsColors.success
            : DsColors.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: DsRadius.smR,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            flat
                ? Icons.remove_rounded
                : up
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 3),
          Text(
            flat
                ? 'No change'
                : '${up ? '+' : '−'}'
                    '${GoldRateDeskCard._fmt(change.abs())} vs yesterday',
            style: DsType.smallStrong(color: color),
          ),
        ],
      ),
    );
  }
}

class _RateColumn extends StatelessWidget {
  const _RateColumn({
    required this.title,
    required this.rows,
    this.muted = false,
  });

  final String title;
  final List<(String, double)> rows;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
          style: DsType.label(color: DsColors.onInkLow),
        ),
        const SizedBox(height: DsSpacing.sm),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: DsType.body(color: DsColors.onInkMedium),
                  ),
                ),
                Text(
                  GoldRateDeskCard._fmt(row.$2),
                  style: DsType.mono(size: 14, weight: FontWeight.w600)
                      .copyWith(
                    color:
                        muted ? DsColors.onInkMedium : DsColors.onInkHigh,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _EmptyYesterday extends StatelessWidget {
  const _EmptyYesterday({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'PREVIOUS',
          style: DsType.label(color: DsColors.onInkLow),
        ),
        const SizedBox(height: DsSpacing.sm),
        Text(
          message ?? 'No earlier rate on record yet.',
          style: DsType.body(color: DsColors.onInkMedium),
        ),
        if (message == null) ...[
          const SizedBox(height: 2),
          Text(
            "Tomorrow's card will compare against today.",
            style: DsType.small(color: DsColors.onInkLow),
          ),
        ],
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  UPDATE DIALOG
// ══════════════════════════════════════════════════════════════════════

/// Sets today's rate. Updates today's row when one exists rather than
/// appending a second one for the same day.
class UpdateGoldRateDialog extends StatefulWidget {
  const UpdateGoldRateDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => const UpdateGoldRateDialog(),
    );
  }

  @override
  State<UpdateGoldRateDialog> createState() => _UpdateGoldRateDialogState();
}

class _UpdateGoldRateDialogState extends State<UpdateGoldRateDialog> {
  final _formKey = GlobalKey<FormState>();
  final _r24 = TextEditingController();
  final _r22 = TextEditingController();
  final _r21 = TextEditingController();
  final _silver = TextEditingController();

  /// Once either derived field is edited by hand, typing a new 24K rate
  /// stops overwriting it.
  bool _derivedEdited = false;
  bool _busy = false;
  String _unit = 'gram';

  List<TextEditingController> get _all => [_r24, _r22, _r21, _silver];

  @override
  void initState() {
    super.initState();
    final rates = context.read<GoldRateProvider>();
    final existing = rates.todayRate ?? rates.latestRate;
    if (existing != null) {
      _r24.text = _num(existing.rate24k);
      _r22.text = _num(existing.rate22k);
      _r21.text = _num(existing.rate21k);
      _silver.text = _num(existing.silverRate);
    }
  }

  static String _num(double v) => v <= 0 ? '' : v.toStringAsFixed(0);

  void _setUnit(String next) {
    if (next == _unit) return;
    convertRateControllers(
      controllers: _all,
      fromUnit: _unit,
      toUnit: next,
    );
    setState(() => _unit = next);
  }

  double _parseToPerGram(TextEditingController c) {
    final v = double.tryParse(c.text) ?? 0;
    return GoldCalc.rateToPerGram(v, _unit);
  }

  @override
  void dispose() {
    _r24.dispose();
    _r22.dispose();
    _r21.dispose();
    _silver.dispose();
    super.dispose();
  }

  void _onBaseChanged(String value) {
    if (_derivedEdited) return;
    final base = double.tryParse(value) ?? 0;
    if (base <= 0) return;
    final derived = GoldCalc.derivedFrom24k(base);
    _r22.text = derived.rate22k.toStringAsFixed(0);
    _r21.text = derived.rate21k.toStringAsFixed(0);
    setState(() {});
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final rates = context.read<GoldRateProvider>();
    final dashboard = context.read<DashboardProvider>();

    setState(() => _busy = true);
    final ok = await rates.saveTodayRate(
      rate24k: _parseToPerGram(_r24),
      rate22k: _parseToPerGram(_r22),
      rate21k: _parseToPerGram(_r21),
      silverRate: _parseToPerGram(_silver),
    );

    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(rates.errorMessage ?? 'Could not save the rate.'),
        ),
      );
      return;
    }

    if (mounted) await dashboard.loadDashboard(context);
    if (!mounted) return;
    navigator.pop(true);
    messenger.showSnackBar(
      const SnackBar(content: Text("Today's gold rate updated.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rates = context.watch<GoldRateProvider>();
    final existingToday = rates.todayRate != null;
    final unitWord = _unit == 'tola' ? 'tola' : 'gram';

    return AppDialogShell(
      title: existingToday ? "Update today's gold rate" : "Set today's gold rate",
      subtitle: 'Enter per $unitWord — stored as per-gram for sales. '
          '22K / 21K derive from 24K; override if needed.',
      icon: Icons.attach_money_rounded,
      maxWidth: 560,
      primaryLabel: 'Save rate',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GoldRateUnitToggle(unit: _unit, onChanged: _setUnit),
            const SizedBox(height: DsSpacing.lg),
            _field(
              controller: _r24,
              label: rateFieldLabel('24K', _unit),
              autofocus: true,
              required: true,
              onChanged: _onBaseChanged,
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _field(
                    controller: _r22,
                    label: rateFieldLabel('22K', _unit),
                    onChanged: (_) => setState(() => _derivedEdited = true),
                  ),
                ),
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  child: _field(
                    controller: _r21,
                    label: rateFieldLabel('21K', _unit),
                    onChanged: (_) => setState(() => _derivedEdited = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _field(
              controller: _silver,
              label: rateFieldLabel('Silver', _unit),
            ),
            if (_unit == 'tola') ...[
              const SizedBox(height: DsSpacing.sm),
              Text(
                '1 tola = ${GoldCalc.gramsPerTola.toStringAsFixed(3)} g',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
            if (rates.yesterdayRate != null) ...[
              const SizedBox(height: DsSpacing.lg),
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
                child: Row(
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      size: 15,
                      color: DsColors.textSecondary,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Text(
                        'Yesterday (per g): 24K '
                        '${GoldRateDeskCard._fmt(rates.yesterdayRate!.rate24k)}'
                        ' · 22K '
                        '${GoldRateDeskCard._fmt(rates.yesterdayRate!.rate22k)}'
                        ' · 21K '
                        '${GoldRateDeskCard._fmt(rates.yesterdayRate!.rate21k)}',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    bool autofocus = false,
    bool required = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      onChanged: onChanged,
      style: DsType.body(),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.attach_money_rounded, size: 18),
      ),
      validator: (v) {
        if (!required) return null;
        final parsed = double.tryParse((v ?? '').trim());
        if (parsed == null || parsed <= 0) return 'Enter the 24K rate';
        return null;
      },
    );
  }
}
