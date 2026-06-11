import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/repair_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit repair" bottom sheet.
class MobileEditRepairModal extends StatefulWidget {
  const MobileEditRepairModal({super.key, required this.repair});

  final RepairModel repair;

  @override
  State<MobileEditRepairModal> createState() => _MobileEditRepairModalState();
}

class _MobileEditRepairModalState extends State<MobileEditRepairModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  late String _status;
  DateTime? _deliveryDate;

  late final TextEditingController _itemDesc;
  late final TextEditingController _weight;
  late final TextEditingController _problem;
  late final TextEditingController _charges;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final r = widget.repair;
    _customerId = r.customerId;
    _status = r.status ?? 'Pending';
    _itemDesc = TextEditingController(text: r.itemDescription ?? '');
    _weight = TextEditingController(text: r.weight?.toString() ?? '');
    _problem = TextEditingController(text: r.problem ?? '');
    _charges = TextEditingController(text: r.charges?.toString() ?? '');
    _deliveryDate = (r.deliveryDate ?? '').isEmpty
        ? null
        : DateTime.tryParse(r.deliveryDate!);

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
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final updated = widget.repair.copyWith(
        customerId: _customerId,
        itemDescription: _itemDesc.text.trim(),
        weight: double.tryParse(_weight.text),
        problem: _problem.text.trim(),
        charges: double.tryParse(_charges.text),
        deliveryDate: _deliveryDate?.toIso8601String().split('T').first,
        status: _status,
      );
      await context.read<RepairProvider>().updateRepair(updated);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Repair updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;
    final fmt = _deliveryDate == null
        ? 'Pick a date'
        : DateFormat('dd MMM yyyy').format(_deliveryDate!);

    return MobileSheetShell(
      title: 'Edit repair',
      subtitle: 'Update piece info, charges or delivery.',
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
            _Section('Customer'),
            _Dropdown<int>(
              label: 'Customer',
              value: _customerId,
              icon: Icons.person_outline_rounded,
              items: [
                for (final c in customers)
                  if (c.id != null)
                    DropdownMenuItem<int>(
                      value: c.id,
                      child: Text(
                        c.phone.isEmpty ? c.name : '${c.name} · ${c.phone}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: (v) => setState(() => _customerId = v),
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
