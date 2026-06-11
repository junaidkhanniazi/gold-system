import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Old gold purchase" dialog. Live calculations preserved:
/// Net = Gross − Stone; Final = Net − Deduction%; Total = Final × Rate.
class AddOldGoldPurchaseModal extends StatefulWidget {
  const AddOldGoldPurchaseModal({super.key});

  @override
  State<AddOldGoldPurchaseModal> createState() =>
      _AddOldGoldPurchaseModalState();
}

class _AddOldGoldPurchaseModalState extends State<AddOldGoldPurchaseModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;

  final _gross = TextEditingController();
  final _stone = TextEditingController();
  final _net = TextEditingController();
  final _deduction = TextEditingController(text: '2');
  final _final = TextEditingController();
  final _rate = TextEditingController();
  final _total = TextEditingController();

  bool _busy = false;

  @override
  void dispose() {
    _gross.dispose();
    _stone.dispose();
    _net.dispose();
    _deduction.dispose();
    _final.dispose();
    _rate.dispose();
    _total.dispose();
    super.dispose();
  }

  void _calcNet() {
    final gross = double.tryParse(_gross.text) ?? 0;
    final stone = double.tryParse(_stone.text) ?? 0;
    _net.text = (gross - stone).toStringAsFixed(3);
    _calcFinal();
  }

  void _calcFinal() {
    final net = double.tryParse(_net.text) ?? 0;
    final ded = double.tryParse(_deduction.text) ?? 0;
    _final.text = (net - net * ded / 100).toStringAsFixed(3);
    _calcTotal();
  }

  void _calcTotal() {
    final w = double.tryParse(_final.text) ?? 0;
    final r = double.tryParse(_rate.text) ?? 0;
    _total.text = (w * r).toStringAsFixed(0);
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
      await context.read<OldGoldProvider>().createPurchase(
            OldGoldPurchaseModel(
              customerId: _customerId,
              grossWeight: double.tryParse(_gross.text),
              stoneWeight: double.tryParse(_stone.text),
              netWeight: double.tryParse(_net.text),
              deductionPercent: double.tryParse(_deduction.text),
              finalWeight: double.tryParse(_final.text),
              rateUsed: double.tryParse(_rate.text),
              totalPaid: double.tryParse(_total.text),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Old gold purchase recorded.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed to save: $e')));
    }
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

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;
    return AppDialogShell(
      title: 'Record old gold purchase',
      subtitle:
          'Net = Gross − Stone · Final = Net − Deduction · Total = Final × Rate.',
      icon: Icons.workspace_premium_outlined,
      maxWidth: 720,
      primaryLabel: 'Save purchase',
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
              title: 'Weight breakdown',
              description: 'Net weight is calculated automatically.',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'Gross weight (g)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    autofocus: true,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Stone weight (g)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Net weight (g)',
                    controller: _net,
                    icon: Icons.calculate_outlined,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Pricing',
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Deduction (%)',
                        controller: _deduction,
                        icon: Icons.percent_rounded,
                        onChanged: (_) => _calcFinal(),
                      ),
                      ModalNumField(
                        label: 'Final weight (g)',
                        controller: _final,
                        icon: Icons.balance_outlined,
                      ),
                      ModalNumField(
                        label: 'Gold rate (per g)',
                        controller: _rate,
                        icon: Icons.attach_money_rounded,
                        required: true,
                        onChanged: (_) => _calcTotal(),
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  ModalNumField(
                    label: 'Total to pay (Rs)',
                    controller: _total,
                    icon: Icons.payments_outlined,
                    required: true,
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
