import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/karigar_model.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit karigar" bottom sheet.
class MobileEditKarigarModal extends StatefulWidget {
  const MobileEditKarigarModal({super.key, required this.karigar});

  final KarigarModel karigar;

  @override
  State<MobileEditKarigarModal> createState() => _MobileEditKarigarModalState();
}

class _MobileEditKarigarModalState extends State<MobileEditKarigarModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.karigar.name ?? '');
    _phoneCtrl = TextEditingController(text: widget.karigar.phone ?? '');
    _addressCtrl =
        TextEditingController(text: widget.karigar.address ?? '');
  }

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
      await context.read<KarigarProvider>().updateKarigar(
            widget.karigar.copyWith(
              name: _nameCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              address: _addressCtrl.text.trim(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Karigar updated.')),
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
      title: 'Edit karigar',
      subtitle: 'Update contact details for this artisan.',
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
