import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Record gold rate" bottom sheet.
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
      await context.read<GoldRateProvider>().addRate(
            GoldRateModel(
              rate24k: double.tryParse(_r24.text) ?? 0,
              rate22k: double.tryParse(_r22.text) ?? 0,
              rate21k: double.tryParse(_r21.text) ?? 0,
              silverRate: double.tryParse(_silver.text) ?? 0,
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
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
    return MobileSheetShell(
      title: 'New gold rate',
      subtitle: "Record today's metal rates — used across sales + reports.",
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
