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

/// "Old gold purchase" dialog.
///
/// Valuation chain, all live:
///   Net    = Gross − Stone            (in the chosen unit)
///   Final  = Net − Deduction%         (impurity/melting loss)
///   Rate   = today's rate for the selected karat  (editable)
///   Total  = Final (in grams) × Rate
///
/// Weights can be entered in gram / tola / masha / **ratti**; they are
/// always stored in grams so reports and the ledger stay comparable.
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

  String _unit = 'gram';
  String _purity = '22k';

  /// True once the operator types over the auto-filled rate, after which
  /// switching karat no longer overwrites what they typed.
  bool _rateEdited = false;

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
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
    _gross.dispose();
    _stone.dispose();
    _net.dispose();
    _deduction.dispose();
    _final.dispose();
    _rate.dispose();
    _total.dispose();
    super.dispose();
  }

  // ── Calculation chain ─────────────────────────────────────────────

  void _applyRateForPurity() {
    if (_rateEdited) return;
    final rate = context.read<GoldRateProvider>().rateFor(_purity);
    _rate.text = rate <= 0 ? '' : rate.toStringAsFixed(0);
    _calcTotal();
  }

  void _calcNet() {
    final gross = double.tryParse(_gross.text) ?? 0;
    final stone = double.tryParse(_stone.text) ?? 0;
    _net.text = GoldCalc.trimWeight(gross - stone);
    _calcFinal();
  }

  void _calcFinal() {
    final net = double.tryParse(_net.text) ?? 0;
    final ded = double.tryParse(_deduction.text) ?? 0;
    _final.text = GoldCalc.trimWeight(net - net * ded / 100);
    _calcTotal();
  }

  void _calcTotal() {
    final grams = GoldCalc.toGrams(double.tryParse(_final.text) ?? 0, _unit);
    final rate = double.tryParse(_rate.text) ?? 0;
    _total.text = (grams * rate).toStringAsFixed(0);
    if (mounted) setState(() {});
  }

  double get _finalGrams =>
      GoldCalc.toGrams(double.tryParse(_final.text) ?? 0, _unit);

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
              totalPaid: double.tryParse(_total.text),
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
    final rates = context.watch<GoldRateProvider>();
    final unitLabel = _unit == 'gram' ? 'g' : _unit;

    return AppDialogShell(
      title: 'Record old gold purchase',
      subtitle:
          'Net = Gross − Stone · Final = Net − Deduction · Total = Final × Rate.',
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
              description:
                  'Weights are stored in grams; pick the unit you weigh in.',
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
                      _calcTotal();
                    },
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Weight breakdown',
              description: 'Net weight is calculated automatically.',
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
                    label: 'Stone weight ($unitLabel)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _calcNet(),
                  ),
                  ModalNumField(
                    label: 'Net weight ($unitLabel)',
                    controller: _net,
                    icon: Icons.calculate_outlined,
                    onChanged: (_) => _calcFinal(),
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
                        label: 'Deduction (%)',
                        controller: _deduction,
                        icon: Icons.percent_rounded,
                        onChanged: (_) => _calcFinal(),
                      ),
                      ModalNumField(
                        label: 'Final weight ($unitLabel)',
                        controller: _final,
                        icon: Icons.balance_outlined,
                        onChanged: (_) => _calcTotal(),
                      ),
                      ModalNumField(
                        label: '${GoldCalc.purityLabel(_purity)} rate (per g)',
                        controller: _rate,
                        icon: Icons.attach_money_rounded,
                        required: true,
                        helper: rates.hasTodayRate
                            ? "Today's rate — editable"
                            : 'No rate entered today; using the latest',
                        onChanged: (_) {
                          _rateEdited = true;
                          _calcTotal();
                        },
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
            AppFormSection(
              title: 'Summary',
              padding: EdgeInsets.zero,
              child: _SummaryStrip(
                finalGrams: _finalGrams,
                unit: _unit,
                purity: _purity,
                rate: double.tryParse(_rate.text) ?? 0,
                total: double.tryParse(_total.text) ?? 0,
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
  });

  final double finalGrams;
  final String unit;
  final String purity;
  final double rate;
  final double total;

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
          _cell('Stored weight', GoldCalc.describeWeight(finalGrams, unit)),
          _cell('Purity', GoldCalc.purityLabel(purity)),
          _cell('Rate', 'Rs ${rate.toStringAsFixed(0)}/g'),
          _cell(
            'Payout',
            'Rs ${total.toStringAsFixed(0)}',
            tone: DsColors.gold700,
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
