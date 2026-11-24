import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/custom_order.dart';
import '../../providers/custom_order_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Create custom order" bottom sheet.
class MobileAddCustomOrderModal extends StatefulWidget {
  const MobileAddCustomOrderModal({super.key});

  @override
  State<MobileAddCustomOrderModal> createState() =>
      _MobileAddCustomOrderModalState();
}

class _MobileAddCustomOrderModalState extends State<MobileAddCustomOrderModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  int? _karigarId;
  String _status = 'Pending';
  DateTime? _deliveryDate;

  final _design = TextEditingController();
  final _estWeight = TextEditingController();
  final _actWeight = TextEditingController();
  final _advance = TextEditingController();
  final _totalPrice = TextEditingController();
  final _discount = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<CustomerProvider>().loadCustomers();
      if (!mounted) return;
      await context.read<KarigarProvider>().loadKarigars();
    });
  }

  @override
  void dispose() {
    _design.dispose();
    _estWeight.dispose();
    _actWeight.dispose();
    _advance.dispose();
    _totalPrice.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deliveryDate ?? DateTime.now(),
      firstDate: DateTime(2024),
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
      final order = CustomOrderModel(
        customerId: _customerId,
        designDetails: _design.text.trim(),
        estimatedWeight: double.tryParse(_estWeight.text),
        actualWeight: double.tryParse(_actWeight.text),
        advancePayment: double.tryParse(_advance.text),
        totalPrice: double.tryParse(_totalPrice.text),
        discount: double.tryParse(_discount.text),
        deliveryDate: _deliveryDate?.toIso8601String().split('T').first,
        karigarId: _karigarId,
        status: _status,
        createdOn: DateTime.now().toIso8601String(),
      );
      final provider = context.read<CustomOrderProvider>();
      final ok = await provider.addOrder(order);
      if (!mounted) return;

      if (!ok) {
        setState(() => _busy = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              provider.errorMessage ?? 'Could not save the custom order.',
            ),
          ),
        );
        return;
      }

      navigator.pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Custom order saved.')),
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
    final karigars = context.watch<KarigarProvider>().karigars;
    final fmt = _deliveryDate == null
        ? 'Pick a date'
        : DateFormat('dd MMM yyyy').format(_deliveryDate!);

    return MobileSheetShell(
      title: 'Create custom order',
      subtitle: 'Capture design, weights, advance and karigar assignment.',
      icon: Icons.design_services_outlined,
      primaryLabel: 'Create order',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section('Parties'),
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
            const SizedBox(height: DsSpacing.md),
            _Dropdown<int>(
              label: 'Karigar',
              value: _karigarId,
              icon: Icons.precision_manufacturing_outlined,
              items: [
                for (final k in karigars)
                  if (k.id != null)
                    DropdownMenuItem<int>(
                      value: k.id,
                      child: Text(k.name ?? '—',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
              ],
              onChanged: (v) => setState(() => _karigarId = v),
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Design'),
            AppFormField(
              label: 'Design details',
              controller: _design,
              prefixIcon: Icons.design_services_outlined,
              required: true,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Describe the design'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Est. weight (g)',
                    controller: _estWeight,
                    icon: Icons.scale_outlined,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Act. weight (g)',
                    controller: _actWeight,
                    icon: Icons.balance_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Total price (Rs)',
              controller: _totalPrice,
              icon: Icons.sell_outlined,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Discount (Rs)',
              controller: _discount,
              icon: Icons.percent_rounded,
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Advance (Rs)',
              controller: _advance,
              icon: Icons.payments_outlined,
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Schedule'),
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
