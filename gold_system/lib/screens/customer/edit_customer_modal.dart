import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../providers/customer_provider.dart';

/// Modern Atelier "Edit customer" dialog. Pre-fills from the supplied
/// [customer] and calls `CustomerProvider.updateCustomer` on save —
/// same flow as the legacy modal.
class EditCustomerModal extends StatefulWidget {
  const EditCustomerModal({super.key, required this.customer});

  final CustomerModel customer;

  @override
  State<EditCustomerModal> createState() => _EditCustomerModalState();
}

class _EditCustomerModalState extends State<EditCustomerModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.customer.name);
    _phoneCtrl = TextEditingController(text: widget.customer.phone);
    _emailCtrl = TextEditingController(text: widget.customer.email);
    _addressCtrl = TextEditingController(text: widget.customer.address);
  }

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
      final updated = widget.customer.copyWith(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        isSynced: 0,
      );
      await context.read<CustomerProvider>().updateCustomer(updated);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Customer updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update customer: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Edit customer',
      subtitle: widget.customer.name.isNotEmpty
          ? 'Editing ${widget.customer.name}.'
          : 'Update contact details and credit balance.',
      icon: Icons.edit_outlined,
      primaryLabel: 'Save changes',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: AppFormSection(
          title: 'Customer details',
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
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Phone is required'
                        : null,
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
