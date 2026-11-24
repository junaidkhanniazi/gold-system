import 'package:assan_jewel/core/phone_validator.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Add customer" bottom sheet.
class MobileAddCustomerModal extends StatefulWidget {
  const MobileAddCustomerModal({super.key});

  @override
  State<MobileAddCustomerModal> createState() => _MobileAddCustomerModalState();
}

class _MobileAddCustomerModalState extends State<MobileAddCustomerModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final provider = context.read<CustomerProvider>();
      final existing = provider.findByPhone(_phoneCtrl.text);
      if (existing != null) {
        setState(() => _busy = false);
        messenger.showSnackBar(SnackBar(
          content: Text(
              'A customer with this phone already exists: ${existing.name}.'),
        ));
        return;
      }
      await provider.addCustomer(
            CustomerModel(
              name: _nameCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              email: _emailCtrl.text.trim(),
              address: _addressCtrl.text.trim(),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Customer added.')),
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
      title: 'Add customer',
      subtitle: 'Just name and phone is enough — fill the rest later.',
      icon: Icons.person_add_alt_1_outlined,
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
              label: 'Customer name',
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
              validator: validatePhone,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Email',
              controller: _emailCtrl,
              prefixIcon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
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
