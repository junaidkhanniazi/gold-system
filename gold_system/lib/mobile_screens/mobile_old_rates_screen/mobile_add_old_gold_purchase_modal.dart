import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../core/gold_calc.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Old gold purchase" bottom sheet.
class MobileAddOldGoldPurchaseModal extends StatefulWidget {
  const MobileAddOldGoldPurchaseModal({super.key});

  @override
  State<MobileAddOldGoldPurchaseModal> createState() =>
      _MobileAddOldGoldPurchaseModalState();
}

class _MobileAddOldGoldPurchaseModalState
    extends State<MobileAddOldGoldPurchaseModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;

  final _gross = TextEditingController();
  final _stone = TextEditingController();
  final _net = TextEditingController();
  final _deduction = TextEditingController(text: '2');
  final _final = TextEditingController();
  final _rate = TextEditingController();
  final _total = TextEditingController();

  String _purity = '22k';
  String _unit = 'gram';
  bool _rateEdited = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<CustomerProvider>().loadCustomers();
      if (!mounted) return;
      final rates = context.read<GoldRateProvider>();
      await rates.loadRates();
      if (!mounted) return;
      _applyRateForPurity();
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

  void _applyRateForPurity() {
    if (_rateEdited) return;
    final rate = context.read<GoldRateProvider>().rateFor(_purity);
    _rate.text = rate <= 0 ? '' : rate.toStringAsFixed(0);
    _calcTotal();
  }

  void _calcNet() {
    final g = double.tryParse(_gross.text) ?? 0;
    final s = double.tryParse(_stone.text) ?? 0;
    _net.text = (g - s).toStringAsFixed(3);
    _calcFinal();
  }

  void _calcFinal() {
    final n = double.tryParse(_net.text) ?? 0;
    final d = double.tryParse(_deduction.text) ?? 0;
    _final.text = (n - n * d / 100).toStringAsFixed(3);
    _calcTotal();
  }

  void _calcTotal() {
    // The rate is per gram, so convert whatever unit was typed first.
    final grams = GoldCalc.toGrams(double.tryParse(_final.text) ?? 0, _unit);
    final r = double.tryParse(_rate.text) ?? 0;
    _total.text = (grams * r).toStringAsFixed(0);
    if (mounted) setState(() {});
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
              // Always persisted in grams; `weightUnit` records the entry unit.
              grossWeight:
                  GoldCalc.toGrams(double.tryParse(_gross.text) ?? 0, _unit),
              stoneWeight:
                  GoldCalc.toGrams(double.tryParse(_stone.text) ?? 0, _unit),
              netWeight:
                  GoldCalc.toGrams(double.tryParse(_net.text) ?? 0, _unit),
              deductionPercent: double.tryParse(_deduction.text),
              finalWeight:
                  GoldCalc.toGrams(double.tryParse(_final.text) ?? 0, _unit),
              rateUsed: double.tryParse(_rate.text),
              purity: _purity,
              weightUnit: _unit,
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
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;

    return MobileSheetShell(
      title: 'Old gold purchase',
      subtitle: "Buy customer's old gold — auto-calculates net, final, total.",
      icon: Icons.account_balance_outlined,
      primaryLabel: 'Record purchase',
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
            _Section('Metal & unit'),
            Row(
              children: [
                Expanded(
                  child: _Dropdown<String>(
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
                      _applyRateForPurity();
                    },
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _Dropdown<String>(
                    label: 'Weight unit',
                    value: _unit,
                    icon: Icons.straighten_outlined,
                    items: [
                      for (final e in GoldCalc.weightUnitLabels.entries)
                        DropdownMenuItem<String>(
                          value: e.key,
                          child: Text(e.value),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _unit = v ?? 'gram');
                      _calcTotal();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Weight breakdown'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Gross (${_unit == "gram" ? "g" : _unit})',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _calcNet(),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Stone (${_unit == "gram" ? "g" : _unit})',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Net (${_unit == "gram" ? "g" : _unit})',
              controller: _net,
              icon: Icons.balance_outlined,
              onChanged: (_) => _calcFinal(),
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Pricing'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Deduction (%)',
                    controller: _deduction,
                    icon: Icons.percent_rounded,
                    onChanged: (_) => _calcFinal(),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Final (g)',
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
              onChanged: (_) {
                _rateEdited = true;
                _calcTotal();
              },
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
