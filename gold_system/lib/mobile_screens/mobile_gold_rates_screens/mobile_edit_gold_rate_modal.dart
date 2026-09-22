import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../core/gold_calc.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';
import '../../screens/gold_rates/rate_unit_toggle.dart';
import '../widgets/mobile_kit.dart';

/// Mobile "Edit gold rate" — top Gram/Tola toggle, fields match unit.
class MobileEditGoldRateModal extends StatefulWidget {
  const MobileEditGoldRateModal({super.key, required this.rate});

  final GoldRateModel rate;

  @override
  State<MobileEditGoldRateModal> createState() =>
      _MobileEditGoldRateModalState();
}

class _MobileEditGoldRateModalState extends State<MobileEditGoldRateModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _r24;
  late final TextEditingController _r22;
  late final TextEditingController _r21;
  late final TextEditingController _silver;
  bool _busy = false;
  String _unit = 'gram';

  List<TextEditingController> get _all => [_r24, _r22, _r21, _silver];

  @override
  void initState() {
    super.initState();
    _r24 = TextEditingController(text: _fmt(widget.rate.rate24k));
    _r22 = TextEditingController(text: _fmt(widget.rate.rate22k));
    _r21 = TextEditingController(text: _fmt(widget.rate.rate21k));
    _silver = TextEditingController(text: _fmt(widget.rate.silverRate));
  }

  static String _fmt(double v) =>
      v <= 0 ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());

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
    final v = double.tryParse(c.text.trim()) ?? 0;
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

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await context.read<GoldRateProvider>().updateRate(
            widget.rate.copyWith(
              rate24k: _parseToPerGram(_r24),
              rate22k: _parseToPerGram(_r22),
              rate21k: _parseToPerGram(_r21),
              silverRate: _parseToPerGram(_silver),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Rate updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      title: 'Edit gold rate',
      subtitle: 'Toggle gram / tola — fields update; saved as per-gram.',
      icon: Icons.edit_outlined,
      primaryLabel: 'Save changes',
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
            _NumField(
              label: rateFieldLabel('24K', _unit),
              controller: _r24,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: rateFieldLabel('22K', _unit),
              controller: _r22,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: rateFieldLabel('21K', _unit),
              controller: _r21,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: rateFieldLabel('Silver', _unit),
              controller: _silver,
              icon: Icons.diamond_outlined,
              required: true,
            ),
            if (_unit == 'tola') ...[
              const SizedBox(height: DsSpacing.sm),
              Text(
                '1 tola = ${GoldCalc.gramsPerTola.toStringAsFixed(3)} g',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.label,
    required this.controller,
    required this.icon,
    this.required = false,
  });
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      prefixIcon: icon,
      hint: '0',
      required: required,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      validator: (v) {
        if (!required && (v == null || v.trim().isEmpty)) return null;
        final n = double.tryParse((v ?? '').trim());
        if (n == null || n <= 0) return 'Enter a valid rate';
        return null;
      },
    );
  }
}
