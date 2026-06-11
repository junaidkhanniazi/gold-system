import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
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
  bool _busy = false;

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
      await context.read<GoldRateProvider>().addRate(
            GoldRateModel(
              rate24k: double.tryParse(_r24.text.trim()) ?? 0,
              rate22k: double.tryParse(_r22.text.trim()) ?? 0,
              rate21k: double.tryParse(_r21.text.trim()) ?? 0,
              silverRate: double.tryParse(_silver.text.trim()) ?? 0,
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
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
      subtitle:
          'Tagged with the current date and time — used by all new sales.',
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
                ),
                _RateField(
                  label: '22K (per gram)',
                  controller: _r22,
                  required: true,
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormRow(
              children: [
                _RateField(
                  label: '21K (per gram)',
                  controller: _r21,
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
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      hint: '0',
      prefixIcon: Icons.attach_money_rounded,
      required: required,
      autofocus: autofocus,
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
