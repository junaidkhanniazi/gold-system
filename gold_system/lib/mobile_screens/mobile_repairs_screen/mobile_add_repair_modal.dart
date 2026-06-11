import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/repair_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Create repair" bottom sheet.
class MobileAddRepairModal extends StatefulWidget {
  const MobileAddRepairModal({super.key});

  @override
  State<MobileAddRepairModal> createState() => _MobileAddRepairModalState();
}

class _MobileAddRepairModalState extends State<MobileAddRepairModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  String _status = 'Pending';
  DateTime? _deliveryDate;

  final _itemDesc = TextEditingController();
  final _weight = TextEditingController();
  final _problem = TextEditingController();
  final _charges = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<CustomerProvider>().loadCustomers();
    });
  }

  @override
  void dispose() {
    _itemDesc.dispose();
    _weight.dispose();
    _problem.dispose();
    _charges.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deliveryDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _deliveryDate = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    if (_customerId == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Pick a customer first.')),
      );
      return;
    }
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final repair = RepairModel(
        customerId: _customerId,
        itemDescription: _itemDesc.text.trim(),
        weight: double.tryParse(_weight.text),
        problem: _problem.text.trim(),
        charges: double.tryParse(_charges.text),
        deliveryDate: _deliveryDate?.toIso8601String().split('T').first,
        status: _status,
        createdOn: DateTime.now().toIso8601String(),
      );
      await context.read<RepairProvider>().addRepair(repair);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Repair created.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _quickAddCustomer() async {
    await MobileSheetShell.show<void>(
      context,
      builder: (_) => const _QuickAddCustomerSheet(),
    );
    if (!mounted) return;
    final cp = context.read<CustomerProvider>();
    await cp.loadCustomers();
    if (!mounted) return;
    if (cp.customers.isNotEmpty) {
      setState(() => _customerId = cp.customers.last.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;
    final fmt = _deliveryDate == null
        ? 'Pick a date'
        : DateFormat('dd MMM yyyy').format(_deliveryDate!);

    return MobileSheetShell(
      title: 'Create repair',
      subtitle: "Log a customer's piece, charges and delivery target.",
      icon: Icons.build_outlined,
      primaryLabel: 'Create repair',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section('Customer'),
            Row(
              children: [
                Expanded(
                  child: _Dropdown<int>(
                    label: 'Customer',
                    value: _customerId,
                    icon: Icons.person_outline_rounded,
                    items: [
                      for (final c in customers)
                        if (c.id != null)
                          DropdownMenuItem<int>(
                            value: c.id,
                            child: Text(
                              c.phone.isEmpty
                                  ? c.name
                                  : '${c.name} · ${c.phone}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                    ],
                    onChanged: (v) => setState(() => _customerId = v),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: AppButton.ghost(
                    label: 'Add',
                    icon: Icons.person_add_alt_1_outlined,
                    size: AppButtonSize.sm,
                    onPressed: _quickAddCustomer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Piece details'),
            AppFormField(
              label: 'Item description',
              controller: _itemDesc,
              prefixIcon: Icons.inventory_2_outlined,
              required: true,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Describe the item'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Problem',
              controller: _problem,
              prefixIcon: Icons.error_outline_rounded,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Weight (g)',
                    controller: _weight,
                    icon: Icons.scale_outlined,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Charges (Rs)',
                    controller: _charges,
                    icon: Icons.payments_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Scheduling'),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'DELIVERY DATE',
                        style: DsType.label(color: DsColors.textSecondary),
                      ),
                      const SizedBox(height: DsSpacing.xs + 2),
                      AppButton.secondary(
                        label: fmt,
                        icon: Icons.calendar_today_rounded,
                        fullWidth: true,
                        onPressed: _pickDate,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _Dropdown<String>(
                    label: 'Status',
                    value: _status,
                    icon: Icons.flag_outlined,
                    items: const [
                      DropdownMenuItem(
                        value: 'Pending',
                        child: Text('Pending'),
                      ),
                      DropdownMenuItem(
                        value: 'In Progress',
                        child: Text('In progress'),
                      ),
                      DropdownMenuItem(
                        value: 'Completed',
                        child: Text('Completed'),
                      ),
                      DropdownMenuItem(
                        value: 'Delivered',
                        child: Text('Delivered'),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => _status = v ?? 'Pending'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddCustomerSheet extends StatefulWidget {
  const _QuickAddCustomerSheet();

  @override
  State<_QuickAddCustomerSheet> createState() => _QuickAddCustomerSheetState();
}

class _QuickAddCustomerSheetState extends State<_QuickAddCustomerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final cp = context.read<CustomerProvider>();
      await cp.addCustomer(
        CustomerModel(
          name: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          createdOn: DateTime.now().toIso8601String(),
        ),
      );
      await cp.loadCustomers();
      if (!mounted) return;
      navigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      title: 'Quick add customer',
      subtitle: 'Name and phone is enough to start.',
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
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Phone is required'
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────
// Shared form primitives (matches add-item-modal style).
// ───────────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.gold700),
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.label,
    required this.controller,
    required this.icon,
  });
  final String label;
  final TextEditingController controller;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      prefixIcon: icon,
      hint: '0',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Enter a valid number';
        return null;
      },
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
  });
  final String label;
  final T? value;
  final IconData icon;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(height: DsSpacing.xs + 2),
        DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          style: DsType.body(),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 18, color: DsColors.ink400),
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
