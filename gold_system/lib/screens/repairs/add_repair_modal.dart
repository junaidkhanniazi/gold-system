import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/repair_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Create repair" dialog.
class AddRepairModal extends StatefulWidget {
  const AddRepairModal({super.key});

  @override
  State<AddRepairModal> createState() => _AddRepairModalState();
}

class _AddRepairModalState extends State<AddRepairModal> {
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
      final cp = context.read<CustomerProvider>();
      await cp.init();
      await cp.loadCustomers();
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

  Future<void> _quickAddCustomer() async {
    final result = await showDialog(
      context: context,
      builder: (_) => const QuickAddCustomerDialog(),
    );
    if (result == null || !mounted) return;
    final cp = context.read<CustomerProvider>();
    await cp.loadCustomers();
    if (!mounted) return;
    setState(() => _customerId = cp.customers.last.id);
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

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;
    return AppDialogShell(
      title: 'Create repair',
      subtitle: 'Log a customer\'s piece, the issue and a delivery target.',
      icon: Icons.build_outlined,
      maxWidth: 720,
      primaryLabel: 'Create repair',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormSection(
              title: 'Customer',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: ModalCustomerPicker(
                value: _customerId,
                customers: customers,
                onChanged: (v) => setState(() => _customerId = v),
                onQuickAdd: _quickAddCustomer,
              ),
            ),
            AppFormSection(
              title: 'Piece details',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                children: [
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
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Weight (g)',
                        controller: _weight,
                        icon: Icons.scale_outlined,
                      ),
                      AppFormField(
                        label: 'Problem',
                        controller: _problem,
                        prefixIcon: Icons.error_outline_rounded,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      ModalNumField(
                        label: 'Charges (Rs)',
                        controller: _charges,
                        icon: Icons.payments_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Scheduling',
              padding: EdgeInsets.zero,
              child: AppFormRow(
                children: [
                  ModalDatePicker(
                    label: 'Delivery date',
                    value: _deliveryDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    onChanged: (d) => setState(() => _deliveryDate = d),
                  ),
                  ModalChoiceField<String>(
                    label: 'Status',
                    value: _status,
                    icon: Icons.flag_outlined,
                    items: const [
                      (value: 'Pending', label: 'Pending'),
                      (value: 'In Progress', label: 'In progress'),
                      (value: 'Completed', label: 'Completed'),
                      (value: 'Delivered', label: 'Delivered'),
                    ],
                    onChanged: (v) =>
                        setState(() => _status = v ?? 'Pending'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
