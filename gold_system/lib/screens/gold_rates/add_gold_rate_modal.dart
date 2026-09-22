import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/gold_rate_provider.dart';
import 'rate_unit_toggle.dart';

/// "Update gold rate" dialog.
///
/// Top toggle: enter rates **per gram** or **per tola**. Fields below
/// match the selected unit; values are always saved as per-gram.
class AddGoldRateModal extends StatefulWidget {
  const AddGoldRateModal({super.key});

  @override
  State<AddGoldRateModal> createState() => _AddGoldRateModalState();
}

class _AddGoldRateModalState extends State<AddGoldRateModal> {
  final _formKey = GlobalKey<FormState>();
  final _r24 = TextEditingController();
  final _r22 = TextEditingController();
  final _r21 = TextEditingController();
  final _silver = TextEditingController();

  /// Stops the 24K field from overwriting a hand-entered 22K/21K rate.
  bool _derivedEdited = false;
  bool _busy = false;
  String _unit = 'gram';

  List<TextEditingController> get _all => [_r24, _r22, _r21, _silver];

  void _setUnit(String next) {
    if (next == _unit) return;
    convertRateControllers(
      controllers: _all,
      fromUnit: _unit,
      toUnit: next,
    );
    setState(() => _unit = next);
  }

  /// Fills 22K and 21K from the 24K rate as typed (same unit as the form).
  void _onBaseChanged(String value) {
    if (_derivedEdited) return;
    final base = double.tryParse(value.trim()) ?? 0;
    if (base <= 0) return;
    final derived = GoldCalc.derivedFrom24k(base);
    _r22.text = derived.rate22k.toStringAsFixed(0);
    _r21.text = derived.rate21k.toStringAsFixed(0);
    setState(() {});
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
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
        const SnackBar(content: Text("Today's rates saved.")),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to save rate: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final unitWord = _unit == 'tola' ? 'tola' : 'gram';
    return AppDialogShell(
      title: 'Update gold rate',
      subtitle: 'Enter per $unitWord — saved as per-gram for sales. '
          '22K / 21K derive from 24K; override if you quote separately.',
      icon: Icons.attach_money_rounded,
      primaryLabel: 'Save rates',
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
            AppFormRow(
              children: [
                _RateField(
                  label: rateFieldLabel('24K', _unit),
                  controller: _r24,
                  required: true,
                  autofocus: true,
                  onChanged: _onBaseChanged,
                ),
                _RateField(
                  label: rateFieldLabel('22K', _unit),
                  controller: _r22,
                  required: true,
                  onChanged: (_) => _derivedEdited = true,
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormRow(
              children: [
                _RateField(
                  label: rateFieldLabel('21K', _unit),
                  controller: _r21,
                  onChanged: (_) => _derivedEdited = true,
                ),
                _RateField(
                  label: rateFieldLabel('Silver', _unit),
                  controller: _silver,
                ),
              ],
            ),
            if (_unit == 'tola') ...[
              const SizedBox(height: DsSpacing.md),
              Text(
                '1 tola = ${GoldCalc.gramsPerTola.toStringAsFixed(3)} g — '
                'converted to per-gram when you save.',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RateField extends StatelessWidget {
  const _RateField({
    required this.label,
    required this.controller,
    this.required = false,
    this.autofocus = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      hint: '0',
      prefixIcon: Icons.attach_money_rounded,
      required: required,
      autofocus: autofocus,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d+(\.\d{0,2})?')),
      ],
      validator: (v) {
        if (!required && (v == null || v.trim().isEmpty)) return null;
        final n = double.tryParse((v ?? '').trim());
        if (n == null || n <= 0) return 'Enter a rate';
        return null;
      },
    );
  }
}
