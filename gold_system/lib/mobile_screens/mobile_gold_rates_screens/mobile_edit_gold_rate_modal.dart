import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit gold rate" bottom sheet.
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

  @override
  void initState() {
    super.initState();
    _r24 = TextEditingController(text: widget.rate.rate24k.toString());
    _r22 = TextEditingController(text: widget.rate.rate22k.toString());
    _r21 = TextEditingController(text: widget.rate.rate21k.toString());
    _silver = TextEditingController(text: widget.rate.silverRate.toString());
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
              rate24k: double.tryParse(_r24.text) ?? 0,
              rate22k: double.tryParse(_r22.text) ?? 0,
              rate21k: double.tryParse(_r21.text) ?? 0,
              silverRate: double.tryParse(_silver.text) ?? 0,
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
      subtitle: 'Correct or update the metal rates for this entry.',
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
            _NumField(
              label: '24K rate (per g)',
              controller: _r24,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: '22K rate (per g)',
              controller: _r22,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: '21K rate (per g)',
              controller: _r21,
              icon: Icons.workspace_premium_outlined,
              required: true,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Silver rate (per g)',
              controller: _silver,
              icon: Icons.diamond_outlined,
              required: true,
            ),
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
