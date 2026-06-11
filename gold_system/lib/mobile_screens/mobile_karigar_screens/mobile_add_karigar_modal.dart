import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/karigar_model.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Add karigar" bottom sheet.
class MobileAddKarigarModal extends StatefulWidget {
  const MobileAddKarigarModal({super.key});

  @override
  State<MobileAddKarigarModal> createState() => _MobileAddKarigarModalState();
}

class _MobileAddKarigarModalState extends State<MobileAddKarigarModal> {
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
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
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
        const SnackBar(content: Text('Karigar created.')),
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
      title: 'Create karigar',
      subtitle: 'Track artisans who craft custom orders.',
      icon: Icons.precision_manufacturing_outlined,
      primaryLabel: 'Create',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormField(
              label: 'Karigar name',
              controller: _nameCtrl,
              prefixIcon: Icons.person_outline_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Name is required'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Phone',
              controller: _phoneCtrl,
              prefixIcon: Icons.call_outlined,
              required: true,
              keyboardType: TextInputType.phone,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Phone is required'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Address',
              controller: _addressCtrl,
              prefixIcon: Icons.location_on_outlined,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
    );
  }
}
