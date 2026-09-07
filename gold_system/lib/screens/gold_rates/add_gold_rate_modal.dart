import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/gold_rate_provider.dart';

/// Modern Atelier "Update gold rate" dialog.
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

  /// Fills 22K and 21K from the 24K rate as it is typed. Shops normally
  /// quote one number; both remain editable for those that do not.
  void _onBaseChanged(String value) {
    if (_derivedEdited) return;
    final base = double.tryParse(value.trim()) ?? 0;
    if (base <= 0) return;
    final derived = GoldCalc.derivedFrom24k(base);
    _r22.text = derived.rate22k.toStringAsFixed(0);
    _r21.text = derived.rate21k.toStringAsFixed(0);
    setState(() {});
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
      // Through saveTodayRate so a second entry on the same day updates
      // today's row instead of stacking a duplicate, which is what made
      // "yesterday's rate" ambiguous.
      final ok = await context.read<GoldRateProvider>().saveTodayRate(
            rate24k: double.tryParse(_r24.text.trim()) ?? 0,
            rate22k: double.tryParse(_r22.text.trim()),
            rate21k: double.tryParse(_r21.text.trim()),
            silverRate: double.tryParse(_silver.text.trim()),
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
    return AppDialogShell(
      title: 'Update gold rate',
      subtitle: '22K and 21K are derived from 24K; override either if you '
          'quote them separately. Applies to all new sales immediately.',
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
            AppFormRow(
              children: [
                _RateField(
                  label: '24K (per gram)',
                  controller: _r24,
                  required: true,
                  autofocus: true,
                  onChanged: _onBaseChanged,
                ),
                _RateField(
                  label: '22K (per gram)',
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
                  label: '21K (per gram)',
                  controller: _r21,
                  onChanged: (_) => _derivedEdited = true,
                ),
                _RateField(
                  label: 'Silver (per gram)',
                  controller: _silver,
                ),
              ],
            ),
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
