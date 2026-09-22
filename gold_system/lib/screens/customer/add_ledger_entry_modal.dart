import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_ledger_entry_model.dart';
import '../../providers/customer_ledger_entry_provider.dart';

/// Dialog to add one prior-khata / adjustment line to a customer ledger.
class AddLedgerEntryModal extends StatefulWidget {
  const AddLedgerEntryModal({super.key, required this.customerId});

  final int customerId;

  @override
  State<AddLedgerEntryModal> createState() => _AddLedgerEntryModalState();
}

class _AddLedgerEntryModalState extends State<AddLedgerEntryModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _dateFmt = DateFormat('dd MMM yyyy');

  DateTime _date = DateTime.now();
  /// true = customer owes (debit); false = received / we owe (credit).
  bool _customerOwes = true;
  bool _busy = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2010),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    setState(() => _busy = true);
    final entry = CustomerLedgerEntryModel(
      customerId: widget.customerId,
      entryDate: _date.toIso8601String(),
      description: _descCtrl.text.trim().isEmpty
          ? (_customerOwes ? 'Prior balance (owing)' : 'Prior credit / received')
          : _descCtrl.text.trim(),
      debit: _customerOwes ? amount : 0,
      credit: _customerOwes ? 0 : amount,
      createdOn: DateTime.now().toIso8601String(),
    );

    final ok =
        await context.read<CustomerLedgerEntryProvider>().addEntry(entry);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.read<CustomerLedgerEntryProvider>().errorMessage ??
                'Failed to add entry.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Add ledger entry',
      subtitle: 'Record prior khata: a charge the customer owes, or an '
          'amount already received / owed by the shop.',
      icon: Icons.post_add_rounded,
      primaryLabel: 'Save entry',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: AppFormSection(
          title: 'Entry details',
          description: 'These lines appear in the customer statement with '
              'sales and payments.',
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _busy ? null : _pickDate,
                borderRadius: DsRadius.smR,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    prefixIcon: Icon(Icons.event_rounded, size: 18),
                    isDense: true,
                  ),
                  child: Text(_dateFmt.format(_date), style: DsType.body()),
                ),
              ),
              const SizedBox(height: DsSpacing.md),
              AppFormField(
                label: 'Description',
                controller: _descCtrl,
                hint: 'e.g. Old khata brought forward',
                prefixIcon: Icons.notes_rounded,
              ),
              const SizedBox(height: DsSpacing.md),
              AppFormField(
                label: 'Amount',
                controller: _amountCtrl,
                hint: '0',
                prefixIcon: Icons.payments_outlined,
                required: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Enter a positive amount';
                  return null;
                },
              ),
              const SizedBox(height: DsSpacing.md),
              Text('Side', style: DsType.label()),
              const SizedBox(height: DsSpacing.xs),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Customer owes'),
                    icon: Icon(Icons.arrow_upward_rounded, size: 16),
                  ),
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Received / we owe'),
                    icon: Icon(Icons.arrow_downward_rounded, size: 16),
                  ),
                ],
                selected: {_customerOwes},
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() => _customerOwes = s.first),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
