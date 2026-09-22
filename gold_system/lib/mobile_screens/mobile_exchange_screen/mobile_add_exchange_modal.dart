import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../core/gold_calc.dart';
import '../../models/exchange_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Gold exchange" bottom sheet.
class MobileAddExchangeModal extends StatefulWidget {
  const MobileAddExchangeModal({super.key});

  @override
  State<MobileAddExchangeModal> createState() => _MobileAddExchangeModalState();
}

class _MobileAddExchangeModalState extends State<MobileAddExchangeModal> {
  final _formKey = GlobalKey<FormState>();
  int? _customerId;
  String _purity = '22K';

  final _oldWeight = TextEditingController();
  final _oldRate = TextEditingController();
  final _deduction = TextEditingController(
    text: GoldCalc.defaultOldGoldDeductionPercent.toString(),
  );
  final _oldValue = TextEditingController();
  final _newPrice = TextEditingController();
  final _balance = TextEditingController();
  final _notes = TextEditingController();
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
      await context.read<ExchangeProvider>().createExchange(
            ExchangeModel(
              customerId: _customerId,
              oldGoldWeight: double.tryParse(_oldWeight.text),
              oldGoldPurity: _purity,
              oldGoldRate: double.tryParse(_oldRate.text),
              oldGoldValue: double.tryParse(_oldValue.text),
              newItemPrice: double.tryParse(_newPrice.text),
              balanceAmount: double.tryParse(_balance.text),
              notes: _notes.text.trim(),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Exchange recorded.')),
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
      title: 'Gold exchange',
      icon: Icons.swap_horiz_rounded,
      primaryLabel: 'Create exchange',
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
            _Section('Old gold'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Weight (g)',
                    controller: _oldWeight,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _calcValue(),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _Dropdown<String>(
                    label: 'Purity',
                    value: _purity,
                    icon: Icons.workspace_premium_outlined,
                    items: const [
                      DropdownMenuItem(value: '24K', child: Text('24K')),
                      DropdownMenuItem(value: '22K', child: Text('22K')),
                      DropdownMenuItem(value: '21K', child: Text('21K')),
                      DropdownMenuItem(value: '18K', child: Text('18K')),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _purity = v ?? '22K';
                        _rateEdited = false;
                      });
                      _applyRateForPurity();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: '${GoldCalc.purityLabel(_purity)} rate (per g)',
              controller: _oldRate,
              icon: Icons.monetization_on_outlined,
              required: true,
              onChanged: (_) {
                _rateEdited = true;
                _calcValue();
              },
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Deduction / kat (%)',
              controller: _deduction,
              icon: Icons.percent_rounded,
              onChanged: (_) => _calcValue(),
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Gold value (Rs)',
              controller: _oldValue,
              icon: Icons.calculate_outlined,
              onChanged: (_) => _calcBalance(),
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('New piece & balance'),
            _NumField(
              label: 'New item price (Rs)',
              controller: _newPrice,
              icon: Icons.shopping_bag_outlined,
              required: true,
              onChanged: (_) => _calcBalance(),
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Balance (Rs)',
              controller: _balance,
              icon: Icons.account_balance_wallet_outlined,
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Notes'),
            AppFormField(
              label: 'Notes',
              controller: _notes,
              prefixIcon: Icons.notes_outlined,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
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
