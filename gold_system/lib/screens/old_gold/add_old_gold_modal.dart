import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../widgets/modal_helpers.dart';
import '../widgets/shop_stock_summary.dart';

/// "Old gold purchase" dialog.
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
  final _deduction = TextEditingController(
    text: GoldCalc.defaultOldGoldDeductionPercent.toString(),
  );
  final _final = TextEditingController();
  final _rate = TextEditingController();
  final _total = TextEditingController();
  final _paid = TextEditingController();

  String _unit = 'gram';
  String _purity = '22k';

  /// True once the operator types over the auto-filled rate, after which
  /// switching karat no longer overwrites what they typed.
  bool _rateEdited = false;

  /// True once the operator edits Kat % — then weight changes won't
  /// reset it back to the Sarafa 12.5% default.
  bool _deductionEdited = false;

  /// True once the operator edits "Total to pay" by hand.
  bool _totalEdited = false;

  /// True once the operator edits "Paid now" — then recalculating the
  /// payout total will not overwrite their partial amount.
  bool _paidEdited = false;

  bool _busy = false;

  /// Last formula breakdown — drives the live summary.
  OldGoldValuation? _valuation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final rates = context.read<GoldRateProvider>();
      await rates.init();
      await rates.loadRates();
      if (!mounted) return;
      await context.read<InventoryProvider>().loadItems();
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
    _paid.dispose();
    super.dispose();
  }

  // ── Calculation chain ─────────────────────────────────────────────

  void _applyRateForPurity() {
    if (_rateEdited) return;
    final rate = context.read<GoldRateProvider>().rateFor(_purity);
    _rate.text = rate <= 0 ? '' : rate.toStringAsFixed(0);
    _revalue();
  }

  void _calcNet() {
    final gross = double.tryParse(_gross.text) ?? 0;
    final stone = double.tryParse(_stone.text) ?? 0;
    _net.text = GoldCalc.trimWeight(gross - stone);
    _totalEdited = false;
    _applyKatIfNeeded();
    _revalue();
  }

  /// Sarafa Kat = 12.5% until the operator overrides it.
  void _applyKatIfNeeded() {
    if (_deductionEdited) return;
    _deduction.text = GoldCalc.defaultOldGoldDeductionPercent.toString();
  }

  /// When [fromNetField] is true, valuation uses the typed net weight
  /// (operator override); otherwise net = gross − stone.
  void _revalue({bool fromNetField = false}) {
    final stoneG =
        GoldCalc.toGrams(double.tryParse(_stone.text) ?? 0, _unit);
    final grossG =
        GoldCalc.toGrams(double.tryParse(_gross.text) ?? 0, _unit);
    final netG = fromNetField
        ? GoldCalc.toGrams(double.tryParse(_net.text) ?? 0, _unit)
        : (grossG - stoneG).clamp(0.0, double.infinity);

    final v = GoldCalc.valuateOldGold(
      grossWeightGrams: netG,
      nonGoldWeightGrams: 0,
      purity: _purity,
      ratePerGram: double.tryParse(_rate.text) ?? 0,
      deductionPercent: double.tryParse(_deduction.text) ??
          GoldCalc.defaultOldGoldDeductionPercent,
    );
    _final.text =
        GoldCalc.trimWeight(GoldCalc.fromGrams(v.pureGoldWeight, _unit));
    if (!_totalEdited) {
      _total.text = v.finalValue.round().toString();
      if (!_paidEdited) {
        _paid.text = _total.text;
      }
    }
    if (mounted) setState(() {});
  }

  double get _finalGrams =>
      GoldCalc.toGrams(double.tryParse(_final.text) ?? 0, _unit);

  double get _totalDue => double.tryParse(_total.text) ?? 0;
  double get _paidNow => double.tryParse(_paid.text) ?? 0;

  ({double amountPaid, double remaining, String status}) get _settlement =>
      OldGoldPurchaseModel.settle(totalDue: _totalDue, paidNow: _paidNow);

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
      await context.read<OldGoldProvider>().createPurchase(
            OldGoldPurchaseModel(
              customerId: _customerId,
              // Weights are persisted in grams regardless of the unit the
              // operator typed in; `weightUnit` records how they entered it.
              grossWeight:
                  GoldCalc.toGrams(double.tryParse(_gross.text) ?? 0, _unit),
              stoneWeight:
                  GoldCalc.toGrams(double.tryParse(_stone.text) ?? 0, _unit),
              netWeight:
                  GoldCalc.toGrams(double.tryParse(_net.text) ?? 0, _unit),
              deductionPercent: double.tryParse(_deduction.text),
              finalWeight: _finalGrams,
              rateUsed: double.tryParse(_rate.text),
              purity: _purity,
              weightUnit: _unit,
              totalPaid: _totalDue,
              amountPaid: settled.amountPaid,
              remainingAmount: settled.remaining,
              paymentStatus: settled.status,
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop(true);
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
    final unitLabel = _unit == 'gram' ? 'g' : _unit;

    return AppDialogShell(
      title: 'Record old gold purchase',
      icon: Icons.workspace_premium_outlined,
      maxWidth: 760,
      primaryLabel: 'Save purchase',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ShopStockSummaryBanner(),
            const SizedBox(height: DsSpacing.lg),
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
              title: 'Metal & unit',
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
                      setState(() {
                        _purity = v ?? '22k';
                        _rateEdited = false; // pick that karat's rate again
                      });
                      _applyRateForPurity();
                    },
                  ),
                  ModalChoiceField<String>(
                    label: 'Weight unit',
                    value: _unit,
                    icon: Icons.straighten_outlined,
                    items: [
                      for (final entry in GoldCalc.weightUnitLabels.entries)
                        (value: entry.key, label: entry.value),
                    ],
                    onChanged: (v) {
                      setState(() => _unit = v ?? 'gram');
                      _revalue();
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
                    label: 'Gross weight ($unitLabel)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    autofocus: true,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Stone / non-gold ($unitLabel)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Net weight ($unitLabel)',
                    controller: _net,
                    icon: Icons.calculate_outlined,
                    onChanged: (_) => _revalue(fromNetField: true),
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Valuation',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                children: [
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Deduction / kat (%)',
                        controller: _deduction,
                        icon: Icons.percent_rounded,
                        onChanged: (_) {
                          _deductionEdited = true;
                          _totalEdited = false;
                          _revalue(fromNetField: true);
                        },
                      ),
                      ModalNumField(
                        label: 'Pure gold ($unitLabel)',
                        controller: _final,
                        icon: Icons.balance_outlined,
                        onChanged: (_) {
                          final pureG = GoldCalc.toGrams(
                            double.tryParse(_final.text) ?? 0,
                            _unit,
                          );
                          final rate = double.tryParse(_rate.text) ?? 0;
                          final factor = GoldCalc.fineness(_purity);
                          final rate24k = factor > 0 ? rate / factor : rate;
                          final ded =
                              double.tryParse(_deduction.text) ?? 0;
                          final goldValue = pureG * rate24k;
                          final finalRs =
                              goldValue * (1 - ded.clamp(0, 100) / 100);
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
                        onChanged: (_) {
                          _rateEdited = true;
                          _revalue(fromNetField: true);
                        },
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
                          _totalEdited = true;
                          if (!_paidEdited) {
                            _paid.text = _total.text;
                          }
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
                  const SizedBox(height: DsSpacing.md),
                  _PayoutStatusStrip(settlement: _settlement),
                ],
              ),
            ),
            AppFormSection(
              title: 'Summary',
              padding: EdgeInsets.zero,
              child: _SummaryStrip(
                finalGrams: _finalGrams,
                unit: _unit,
                purity: _purity,
                rate: double.tryParse(_rate.text) ?? 0,
                total: _totalDue,
                paid: _settlement.amountPaid,
                remaining: _settlement.remaining,
                status: _settlement.status,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reads back what will actually be stored — grams and the derived value —
/// so an operator entering ratti can confirm the conversion before saving.
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.finalGrams,
    required this.unit,
    required this.purity,
    required this.rate,
    required this.total,
    required this.paid,
    required this.remaining,
    required this.status,
  });

  final double finalGrams;
  final String unit;
  final String purity;
  final double rate;
  final double total;
  final double paid;
  final double remaining;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.md,
      ),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Row(
        children: [
          _cell('Pure gold', GoldCalc.describeWeight(finalGrams, unit)),
          _cell('Purity', GoldCalc.purityLabel(purity)),
          _cell('Payout due', 'Rs ${total.toStringAsFixed(0)}'),
          _cell(
            'Still to pay',
            'Rs ${remaining.toStringAsFixed(0)}',
            tone: remaining > 0 ? DsColors.warning : DsColors.gold700,
          ),
        ],
      ),
    );
  }

  Widget _cell(String label, String value, {Color? tone}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: DsType.label(color: DsColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            style: DsType.bodyStrong(color: tone ?? DsColors.ink900),
          ),
        ],
      ),
    );
  }
}

class _PayoutStatusStrip extends StatelessWidget {
  const _PayoutStatusStrip({required this.settlement});

  final ({double amountPaid, double remaining, String status}) settlement;

  @override
  Widget build(BuildContext context) {
    final status = settlement.status;
    final Color tone;
    final String label;
    switch (status) {
      case 'paid':
        tone = DsColors.success;
        label = 'Fully paid';
        break;
      case 'partial':
        tone = DsColors.warning;
        label = 'Partial — Rs ${settlement.remaining.toStringAsFixed(0)} still to pay';
        break;
      default:
        tone = DsColors.danger;
        label = 'Unpaid — Rs ${settlement.remaining.toStringAsFixed(0)} still to pay';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.md,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: DsRadius.mdR,
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: tone),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: DsType.smallStrong(color: tone),
            ),
          ),
          Text(
            status.toUpperCase(),
            style: DsType.label(color: tone),
          ),
        ],
      ),
    );
  }
}
