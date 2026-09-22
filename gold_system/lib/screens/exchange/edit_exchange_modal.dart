import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/exchange_model.dart';
import '../../core/gold_calc.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/exchange_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Edit gold exchange" dialog.
class EditExchangeModal extends StatefulWidget {
  const EditExchangeModal({super.key, required this.exchange});

  final ExchangeModel exchange;

  @override
  State<EditExchangeModal> createState() => _EditExchangeModalState();
}

class _EditExchangeModalState extends State<EditExchangeModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  late String _purity;

  late final TextEditingController _oldWeight;
  late final TextEditingController _oldRate;
  late final TextEditingController _deduction;
  late final TextEditingController _oldValue;
  late final TextEditingController _newPrice;
  late final TextEditingController _balance;
  late final TextEditingController _notes;

  bool _rateEdited = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.exchange;
    _customerId = e.customerId;
    _purity = e.oldGoldPurity ?? '22K';
    _oldWeight = TextEditingController(text: e.oldGoldWeight?.toString() ?? '');
    _oldRate = TextEditingController(text: e.oldGoldRate?.toString() ?? '');
    _deduction = TextEditingController(
      text: GoldCalc.defaultOldGoldDeductionPercent.toString(),
    );
    // An existing exchange keeps the rate it was struck at. Only a record
    // saved without one adopts today's rate.
    _rateEdited = (e.oldGoldRate ?? 0) > 0;
    _oldValue = TextEditingController(text: e.oldGoldValue?.toString() ?? '');
    _newPrice = TextEditingController(text: e.newItemPrice?.toString() ?? '');
    _balance = TextEditingController(text: e.balanceAmount?.toString() ?? '');
    _notes = TextEditingController(text: e.notes ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cp = context.read<CustomerProvider>();
      await cp.init();
      await cp.loadCustomers();
      if (!mounted) return;
      final rates = context.read<GoldRateProvider>();
      await rates.init();
      await rates.loadRates();
      if (!mounted) return;
      _applyRateForPurity();
    });
  }

  @override
  void dispose() {
    _oldWeight.dispose();
    _oldRate.dispose();
    _deduction.dispose();
    _oldValue.dispose();
    _newPrice.dispose();
    _balance.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _applyRateForPurity() {
    if (_rateEdited) return;
    final rate = context.read<GoldRateProvider>().rateFor(_purity);
    if (rate <= 0) return;
    _oldRate.text = rate.toStringAsFixed(0);
    _calcValue();
  }

  void _calcValue() {
    final v = GoldCalc.valuateOldGold(
      grossWeightGrams: double.tryParse(_oldWeight.text) ?? 0,
      nonGoldWeightGrams: 0,
      purity: _purity,
      ratePerGram: double.tryParse(_oldRate.text) ?? 0,
      deductionPercent: double.tryParse(_deduction.text) ?? 0,
    );
    _oldValue.text = v.finalValue.round().toString();
    _calcBalance();
  }

  void _calcBalance() {
    final v = double.tryParse(_oldValue.text) ?? 0;
    final p = double.tryParse(_newPrice.text) ?? 0;
    _balance.text = (p - v).toStringAsFixed(0);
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
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final updated = widget.exchange.copyWith(
        customerId: _customerId,
        oldGoldWeight: double.tryParse(_oldWeight.text),
        oldGoldPurity: _purity,
        oldGoldRate: double.tryParse(_oldRate.text),
        oldGoldValue: double.tryParse(_oldValue.text),
        newItemPrice: double.tryParse(_newPrice.text),
        balanceAmount: double.tryParse(_balance.text),
        notes: _notes.text.trim(),
      );
      await context.read<ExchangeProvider>().updateExchange(updated);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Exchange updated.')),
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
      title: 'Edit gold exchange',
      subtitle: 'Adjust the old-gold valuation or new-item price.',
      icon: Icons.edit_outlined,
      maxWidth: 720,
      primaryLabel: 'Save changes',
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
              title: 'Old gold',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                children: [
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Weight (g)',
                        controller: _oldWeight,
                        icon: Icons.scale_outlined,
                        required: true,
                        onChanged: (_) => _calcValue(),
                      ),
                      ModalChoiceField<String>(
                        label: 'Purity',
                        value: _purity,
                        icon: Icons.workspace_premium_outlined,
                        items: const [
                          (value: '24K', label: '24K'),
                          (value: '22K', label: '22K'),
                          (value: '21K', label: '21K'),
                          (value: '18K', label: '18K'),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _purity = v ?? '22K';
                            _rateEdited = false;
                          });
                          _applyRateForPurity();
                        },
                      ),
                      ModalNumField(
                        label: '${GoldCalc.purityLabel(_purity)} rate (per g)',
                        controller: _oldRate,
                        icon: Icons.monetization_on_outlined,
                        required: true,
                        helper: "Today's rate — editable",
                        onChanged: (_) {
                          _rateEdited = true;
                          _calcValue();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Deduction / kat (%)',
                        controller: _deduction,
                        icon: Icons.percent_rounded,
                        onChanged: (_) => _calcValue(),
                      ),
                      ModalNumField(
                        label: 'Gold value (Rs)',
                        controller: _oldValue,
                        icon: Icons.calculate_outlined,
                        helper: 'After deduction — editable',
                        onChanged: (_) => _calcBalance(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'New piece & balance',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'New item price (Rs)',
                    controller: _newPrice,
                    icon: Icons.shopping_bag_outlined,
                    required: true,
                    onChanged: (_) => _calcBalance(),
                  ),
                  ModalNumField(
                    label: 'Balance (Rs)',
                    controller: _balance,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Notes',
              padding: EdgeInsets.zero,
              child: AppFormField(
                label: 'Notes',
                controller: _notes,
                prefixIcon: Icons.notes_outlined,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
