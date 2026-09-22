import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Edit old gold purchase" dialog.
class EditOldGoldPurchaseModal extends StatefulWidget {
  const EditOldGoldPurchaseModal({super.key, required this.purchase});

  final OldGoldPurchaseModel purchase;

  @override
  State<EditOldGoldPurchaseModal> createState() =>
      _EditOldGoldPurchaseModalState();
}

class _EditOldGoldPurchaseModalState extends State<EditOldGoldPurchaseModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;

  late final TextEditingController _gross;
  late final TextEditingController _stone;
  late final TextEditingController _net;
  late final TextEditingController _deduction;
  late final TextEditingController _final;
  late final TextEditingController _rate;
  late final TextEditingController _total;
  late final TextEditingController _paid;
  bool _paidEdited = true; // keep saved paid amount unless user clears it

  String _purity = '22k';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _customerId = widget.purchase.customerId;
    _purity = widget.purchase.purity ?? '22k';
    _gross = TextEditingController(
        text: widget.purchase.grossWeight?.toString() ?? '');
    _stone = TextEditingController(
        text: widget.purchase.stoneWeight?.toString() ?? '');
    _net = TextEditingController(
        text: widget.purchase.netWeight?.toString() ?? '');
    _deduction = TextEditingController(
        text: widget.purchase.deductionPercent?.toString() ??
            GoldCalc.defaultOldGoldDeductionPercent.toString());
    _final = TextEditingController(
        text: widget.purchase.finalWeight?.toString() ?? '');
    _rate = TextEditingController(
        text: widget.purchase.rateUsed?.toString() ?? '');
    _total = TextEditingController(
        text: widget.purchase.totalPaid?.toString() ?? '');
    _paid = TextEditingController(
        text: (widget.purchase.amountPaid ?? 0).toStringAsFixed(0));
  }

  @override
  void dispose() {
    _gross.dispose();
    _stone.dispose();
    _net.dispose();
    _deduction.dispose();
    _final.dispose();
    _rate.dispose();
    _total.dispose();
    _paid.dispose();
    super.dispose();
  }

  void _calcNet() {
    final gross = double.tryParse(_gross.text) ?? 0;
    final stone = double.tryParse(_stone.text) ?? 0;
    _net.text = GoldCalc.trimWeight(gross - stone);
    _revalue();
  }

  void _revalue({bool fromNetField = false}) {
    final gross = double.tryParse(_gross.text) ?? 0;
    final stone = double.tryParse(_stone.text) ?? 0;
    final net = fromNetField
        ? (double.tryParse(_net.text) ?? 0)
        : (gross - stone).clamp(0.0, double.infinity);

    final v = GoldCalc.valuateOldGold(
      grossWeightGrams: net,
      nonGoldWeightGrams: 0,
      purity: _purity,
      ratePerGram: double.tryParse(_rate.text) ?? 0,
      deductionPercent: double.tryParse(_deduction.text) ?? 0,
    );
    _final.text = GoldCalc.trimWeight(v.pureGoldWeight);
    _total.text = v.finalValue.round().toString();
    if (!_paidEdited) _paid.text = _total.text;
    setState(() {});
  }

  ({double amountPaid, double remaining, String status}) get _settlement =>
      OldGoldPurchaseModel.settle(
        totalDue: double.tryParse(_total.text) ?? 0,
        paidNow: double.tryParse(_paid.text) ?? 0,
      );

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
      final settled = _settlement;
      await context.read<OldGoldProvider>().updatePurchase(
            widget.purchase.copyWith(
              customerId: _customerId,
              grossWeight: double.tryParse(_gross.text),
              stoneWeight: double.tryParse(_stone.text),
              netWeight: double.tryParse(_net.text),
              deductionPercent: double.tryParse(_deduction.text),
              finalWeight: double.tryParse(_final.text),
              rateUsed: double.tryParse(_rate.text),
              purity: _purity,
              totalPaid: double.tryParse(_total.text),
              amountPaid: settled.amountPaid,
              remainingAmount: settled.remaining,
              paymentStatus: settled.status,
              isSynced: 0,
            ),
          );
      if (!mounted) return;
      navigator.pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Purchase updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed to update: $e')));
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
      title: 'Edit old gold purchase',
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
              title: 'Metal',
              description: widget.purchase.weightUnit == null ||
                      widget.purchase.weightUnit == 'gram'
                  ? 'Weights are shown in grams.'
                  : 'Originally entered in '
                      '${GoldCalc.weightUnitLabels[widget.purchase.weightUnit] ?? widget.purchase.weightUnit}; '
                      'shown here in grams.',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalChoiceField<String>(
                    label: 'Karat / purity',
                    value: _purity,
                    icon: Icons.verified_outlined,
                    items: [
                      for (final code in GoldCalc.purityCodes)
                        (value: code, label: GoldCalc.purityLabel(code)),
                    ],
                    onChanged: (v) {
                      setState(() => _purity = v ?? '22k');
                      final rate =
                          context.read<GoldRateProvider>().rateFor(_purity);
                      if (rate > 0) {
                        _rate.text = rate.toStringAsFixed(0);
                      }
                      _revalue(fromNetField: true);
                    },
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Weight breakdown',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'Gross weight (g)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Stone / non-gold (g)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Net weight (g)',
                    controller: _net,
                    icon: Icons.calculate_outlined,
                    onChanged: (_) => _revalue(fromNetField: true),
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
                        label: 'Deduction / kat (%)',
                        controller: _deduction,
                        icon: Icons.percent_rounded,
                        onChanged: (_) => _revalue(fromNetField: true),
                      ),
                      ModalNumField(
                        label: 'Pure gold (g)',
                        controller: _final,
                        icon: Icons.balance_outlined,
                        onChanged: (_) {
                          final pure = double.tryParse(_final.text) ?? 0;
                          final rate = double.tryParse(_rate.text) ?? 0;
                          final factor = GoldCalc.fineness(_purity);
                          final rate24k = factor > 0 ? rate / factor : rate;
                          final ded = double.tryParse(_deduction.text) ?? 0;
                          final finalRs =
                              pure * rate24k * (1 - ded.clamp(0, 100) / 100);
                          _total.text = finalRs.round().toString();
                          if (!_paidEdited) _paid.text = _total.text;
                          setState(() {});
                        },
                      ),
                      ModalNumField(
                        label: '${GoldCalc.purityLabel(_purity)} rate (per g)',
                        controller: _rate,
                        icon: Icons.attach_money_rounded,
                        required: true,
                        onChanged: (_) => _revalue(fromNetField: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Total to pay (Rs)',
                        controller: _total,
                        icon: Icons.payments_outlined,
                        required: true,
                        onChanged: (_) {
                          if (!_paidEdited) _paid.text = _total.text;
                          setState(() {});
                        },
                      ),
                      ModalNumField(
                        label: 'Paid now (Rs)',
                        controller: _paid,
                        icon: Icons.money_rounded,
                        required: true,
                        onChanged: (_) {
                          _paidEdited = true;
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.sm),
                  Text(
                    'Status: ${_settlement.status.toUpperCase()}'
                    ' · Still to pay Rs ${_settlement.remaining.toStringAsFixed(0)}',
                    style: DsType.small(color: DsColors.textSecondary),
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
