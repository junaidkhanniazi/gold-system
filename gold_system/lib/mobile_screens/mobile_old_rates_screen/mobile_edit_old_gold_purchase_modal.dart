import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../core/gold_calc.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit old gold purchase" bottom sheet.
class MobileEditOldGoldPurchaseModal extends StatefulWidget {
  const MobileEditOldGoldPurchaseModal({super.key, required this.purchase});

  final OldGoldPurchaseModel purchase;

  @override
  State<MobileEditOldGoldPurchaseModal> createState() =>
      _MobileEditOldGoldPurchaseModalState();
}

class _MobileEditOldGoldPurchaseModalState
    extends State<MobileEditOldGoldPurchaseModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  late String _purity;

  late final TextEditingController _gross;
  late final TextEditingController _stone;
  late final TextEditingController _net;
  late final TextEditingController _deduction;
  late final TextEditingController _final;
  late final TextEditingController _rate;
  late final TextEditingController _total;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _customerId = widget.purchase.customerId;
    _purity = widget.purchase.purity ?? '22k';
    _gross = TextEditingController(
      text: widget.purchase.grossWeight?.toString() ?? '',
    );
    _stone = TextEditingController(
      text: widget.purchase.stoneWeight?.toString() ?? '',
    );
    _net = TextEditingController(
      text: widget.purchase.netWeight?.toString() ?? '',
    );
    _deduction = TextEditingController(
      text: widget.purchase.deductionPercent?.toString() ??
          GoldCalc.defaultOldGoldDeductionPercent.toString(),
    );
    _final = TextEditingController(
      text: widget.purchase.finalWeight?.toString() ?? '',
    );
    _rate = TextEditingController(
      text: widget.purchase.rateUsed?.toString() ?? '',
    );
    _total = TextEditingController(
      text: widget.purchase.totalPaid?.toString() ?? '',
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<CustomerProvider>().loadCustomers();
    });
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
    super.dispose();
  }

  void _calcNet() {
    final g = double.tryParse(_gross.text) ?? 0;
    final s = double.tryParse(_stone.text) ?? 0;
    _net.text = GoldCalc.trimWeight(g - s);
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
    setState(() {});
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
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
              isSynced: 0,
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Purchase updated.')),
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

    return MobileSheetShell(
      title: 'Edit old gold purchase',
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
            _Section('Metal'),
            _Dropdown<String>(
              label: 'Karat / purity',
              value: _purity,
              icon: Icons.verified_outlined,
              items: [
                for (final code in GoldCalc.purityCodes)
                  DropdownMenuItem<String>(
                    value: code,
                    child: Text(GoldCalc.purityLabel(code)),
                  ),
              ],
              onChanged: (v) {
                setState(() => _purity = v ?? '22k');
                _revalue(fromNetField: true);
              },
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Weight breakdown'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Gross (g)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _calcNet(),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Stone (g)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Net (g)',
              controller: _net,
              icon: Icons.balance_outlined,
              onChanged: (_) => _revalue(fromNetField: true),
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Pricing'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Deduction / kat (%)',
                    controller: _deduction,
                    icon: Icons.percent_rounded,
                    onChanged: (_) => _revalue(fromNetField: true),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Pure gold (g)',
                    controller: _final,
                    icon: Icons.balance_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: '${GoldCalc.purityLabel(_purity)} rate (per g)',
              controller: _rate,
              icon: Icons.attach_money_rounded,
              required: true,
              onChanged: (_) => _revalue(fromNetField: true),
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Total to pay (Rs)',
              controller: _total,
              icon: Icons.payments_outlined,
              required: true,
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
    this.required = false,
    this.onChanged,
  });
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool required;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      prefixIcon: icon,
      hint: '0',
      required: required,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      onChanged: onChanged,
      validator: (v) {
        if (!required && (v == null || v.trim().isEmpty)) return null;
        final n = double.tryParse((v ?? '').trim());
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
