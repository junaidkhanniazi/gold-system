import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/custom_order.dart';
import '../../providers/customer_provider.dart';
import '../../providers/custom_order_provider.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Create custom order" dialog.
class AddCustomOrderModal extends StatefulWidget {
  const AddCustomOrderModal({super.key});

  @override
  State<AddCustomOrderModal> createState() => _AddCustomOrderModalState();
}

class _AddCustomOrderModalState extends State<AddCustomOrderModal> {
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
        // Keep the dialog open with the entered details intact so the
        // operator can retry instead of losing the form.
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
        SnackBar(
          content: Text(
            'Custom order saved for '
            '${_design.text.trim().isEmpty ? "customer" : _design.text.trim()}.',
          ),
        ),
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

    return AppDialogShell(
      title: 'Create custom order',
      subtitle: 'Capture the design, weights, advance and karigar assignment.',
      icon: Icons.design_services_outlined,
      maxWidth: 720,
      primaryLabel: 'Create order',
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
              title: 'Design',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormField(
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
            ),
            AppFormSection(
              title: 'Weights & advance',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'Estimated weight (g)',
                    controller: _estWeight,
                    icon: Icons.scale_outlined,
                  ),
                  ModalNumField(
                    label: 'Actual weight (g)',
                    controller: _actWeight,
                    icon: Icons.balance_outlined,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Pricing',
              padding: EdgeInsets.zero,
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'Total price (Rs)',
                    controller: _totalPrice,
                    icon: Icons.sell_outlined,
                  ),
                  ModalNumField(
                    label: 'Discount (Rs)',
                    controller: _discount,
                    icon: Icons.percent_rounded,
                  ),
                  ModalNumField(
                    label: 'Advance (Rs)',
                    controller: _advance,
                    icon: Icons.payments_outlined,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Assignment & schedule',
              padding: EdgeInsets.zero,
              child: AppFormRow(
                children: [
                  ModalDatePicker(
                    label: 'Delivery date',
                    value: _deliveryDate,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2100),
                    onChanged: (d) => setState(() => _deliveryDate = d),
                  ),
                  ModalKarigarPicker(
                    value: _karigarId,
                    karigars: karigars,
                    onChanged: (v) => setState(() => _karigarId = v),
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
