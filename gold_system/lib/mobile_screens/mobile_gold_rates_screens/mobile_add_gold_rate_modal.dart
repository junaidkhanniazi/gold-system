import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../providers/gold_rate_provider.dart';
import '../../screens/gold_rates/rate_unit_toggle.dart';
import '../widgets/mobile_kit.dart';

/// Mobile "Record gold rate" — top Gram/Tola toggle, fields match unit.
class MobileAddGoldRateModal extends StatefulWidget {
  const MobileAddGoldRateModal({super.key});

  @override
  State<MobileAddGoldRateModal> createState() => _MobileAddGoldRateModalState();
}

class _MobileAddGoldRateModalState extends State<MobileAddGoldRateModal> {
  final _formKey = GlobalKey<FormState>();
  final _r24 = TextEditingController();
  final _r22 = TextEditingController();
  final _r21 = TextEditingController();
  final _silver = TextEditingController();
  bool _busy = false;
  bool _derivedEdited = false;
  String _unit = 'gram';

  List<TextEditingController> get _all => [_r24, _r22, _r21, _silver];

  @override
  void dispose() {
    _r24.dispose();
    _r22.dispose();
    _r21.dispose();
    _silver.dispose();
    super.dispose();
  }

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

  void _onBaseChanged(String value) {
    if (_derivedEdited) return;
    final base = double.tryParse(value.trim()) ?? 0;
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
    setState(() => _busy = true);
    try {
      final ok = await context.read<GoldRateProvider>().saveTodayRate(
            rate24k: _parseToPerGram(_r24),
            rate22k: _parseToPerGram(_r22),
            rate21k: _parseToPerGram(_r21),
            silverRate: _parseToPerGram(_silver),
          );
      if (!mounted) return;
      if (!ok) {
        setState(() => _busy = false);
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not save the rate.')),
        );
        return;
      }
      navigator.pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Rate recorded.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final unitWord = _unit == 'tola' ? 'tola' : 'gram';
    return MobileSheetShell(
      title: 'New gold rate',
      subtitle: 'Enter per $unitWord — stored as per-gram for sales. '
          '22K / 21K derive from 24K and stay editable.',
      icon: Icons.show_chart_rounded,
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
            _NumField(
              label: rateFieldLabel('24K', _unit),
              controller: _r24,
              icon: Icons.workspace_premium_outlined,
              required: true,
              onChanged: _onBaseChanged,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: rateFieldLabel('22K', _unit),
              controller: _r22,
              icon: Icons.workspace_premium_outlined,
              required: true,
              onChanged: (_) => _derivedEdited = true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: rateFieldLabel('21K', _unit),
              controller: _r21,
              icon: Icons.workspace_premium_outlined,
              required: true,
              onChanged: (_) => _derivedEdited = true,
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
    this.onChanged,
  });
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool required;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      prefixIcon: icon,
      hint: '0',
      required: required,
      onChanged: onChanged,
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
