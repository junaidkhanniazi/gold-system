import 'package:assan_jewel/core/phone_validator.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../providers/customer_provider.dart';

/// Modern Atelier "Add customer" dialog. Same provider behavior
/// (`CustomerProvider.addCustomer`) as the legacy modal.
class AddCustomerModal extends StatefulWidget {
  const AddCustomerModal({super.key});

  @override
  State<AddCustomerModal> createState() => _AddCustomerModalState();
}

class _AddCustomerModalState extends State<AddCustomerModal> {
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
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to add customer: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Add customer',
      subtitle: 'Save contact and credit balance details.',
      icon: Icons.person_add_alt_1_rounded,
      primaryLabel: 'Create customer',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: AppFormSection(
          title: 'Customer details',
          description: 'Used on invoices, receipts and reports.',
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppFormField(
                label: 'Full name',
                controller: _nameCtrl,
                hint: 'e.g. Ahsan Ali',
                prefixIcon: Icons.person_outline_rounded,
                required: true,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: DsSpacing.md),
              AppFormRow(
                children: [
                  AppFormField(
                    label: 'Phone',
                    controller: _phoneCtrl,
                    hint: '+92 …',
                    prefixIcon: Icons.call_outlined,
                    keyboardType: TextInputType.phone,
                    required: true,
                    validator: validatePhone,
                  ),
                  AppFormField(
                    label: 'Email',
                    controller: _emailCtrl,
                    hint: 'you@shop.com',
                    prefixIcon: Icons.alternate_email_rounded,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return null;
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                          .hasMatch(value)) {
                        return 'Invalid email';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: DsSpacing.md),
              AppFormField(
                label: 'Address',
                controller: _addressCtrl,
                hint: 'Street, area, city',
                prefixIcon: Icons.place_outlined,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
