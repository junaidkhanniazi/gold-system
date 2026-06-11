import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';

/// Modern Atelier "Edit gold rate" dialog.
class EditGoldRateModal extends StatefulWidget {
  const EditGoldRateModal({super.key, required this.rate});

  final GoldRateModel rate;

  @override
  State<EditGoldRateModal> createState() => _EditGoldRateModalState();
}

class _EditGoldRateModalState extends State<EditGoldRateModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _r24;
  late final TextEditingController _r22;
  late final TextEditingController _r21;
  late final TextEditingController _silver;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _r24 = TextEditingController(text: widget.rate.rate24k.toStringAsFixed(0));
    _r22 = TextEditingController(text: widget.rate.rate22k.toStringAsFixed(0));
    _r21 = TextEditingController(text: widget.rate.rate21k.toStringAsFixed(0));
    _silver = TextEditingController(
      text: widget.rate.silverRate.toStringAsFixed(0),
    );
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
      await context.read<GoldRateProvider>().updateRate(
            widget.rate.copyWith(
              rate24k: double.tryParse(_r24.text.trim()) ?? 0,
              rate22k: double.tryParse(_r22.text.trim()) ?? 0,
              rate21k: double.tryParse(_r21.text.trim()) ?? 0,
              silverRate: double.tryParse(_silver.text.trim()) ?? 0,
              isSynced: 0,
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Rates updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update rate: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Edit gold rate',
      subtitle:
          'Editing a past rate does NOT affect previously recorded sales — only new ones.',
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
            AppFormRow(
              children: [
                _RateField(
                  label: '24K (per gram)',
                  controller: _r24,
                  autofocus: true,
                ),
                _RateField(label: '22K (per gram)', controller: _r22),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormRow(
              children: [
                _RateField(label: '21K (per gram)', controller: _r21),
                _RateField(label: 'Silver (per gram)', controller: _silver),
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
    this.autofocus = false,
  });

  final String label;
  final TextEditingController controller;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      hint: '0',
      prefixIcon: Icons.attach_money_rounded,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d+(\.\d{0,2})?')),
      ],
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Enter a valid rate';
        return null;
      },
    );
  }
}
