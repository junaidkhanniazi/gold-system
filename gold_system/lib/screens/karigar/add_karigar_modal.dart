import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/karigar_model.dart';
import '../../providers/karigar_provider.dart';

/// Modern Atelier "Add karigar" dialog.
class AddKarigarModal extends StatefulWidget {
  const AddKarigarModal({super.key});

  @override
  State<AddKarigarModal> createState() => _AddKarigarModalState();
}

class _AddKarigarModalState extends State<AddKarigarModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await context.read<KarigarProvider>().addKarigar(
            KarigarModel(
              name: _nameCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              address: _addressCtrl.text.trim(),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Karigar added.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to add karigar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Add karigar',
      subtitle: 'Craftsmen you assign repairs and custom orders to.',
      icon: Icons.precision_manufacturing_outlined,
      primaryLabel: 'Create karigar',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormField(
              label: 'Full name',
              controller: _nameCtrl,
              hint: 'e.g. Imran Ustad',
              prefixIcon: Icons.person_outline_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Phone',
              controller: _phoneCtrl,
              hint: '+92 …',
              prefixIcon: Icons.call_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Address',
              controller: _addressCtrl,
              hint: 'Optional address',
              prefixIcon: Icons.place_outlined,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
