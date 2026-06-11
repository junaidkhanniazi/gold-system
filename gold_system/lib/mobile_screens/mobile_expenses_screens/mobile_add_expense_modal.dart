import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Add expense" bottom sheet.
class MobileAddExpenseModal extends StatefulWidget {
  const MobileAddExpenseModal({super.key});

  @override
  State<MobileAddExpenseModal> createState() => _MobileAddExpenseModalState();
}

class _MobileAddExpenseModalState extends State<MobileAddExpenseModal> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _categoryCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await context.read<ExpenseProvider>().addExpense(
            ExpenseModel(
              title: _titleCtrl.text.trim(),
              category: _categoryCtrl.text.trim(),
              amount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
              expenseDate: _date.toIso8601String().split('T').first,
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Expense recorded.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd MMM yyyy').format(_date);

    return MobileSheetShell(
      title: 'Add expense',
      subtitle: 'Capture a business expense for your books.',
      icon: Icons.account_balance_wallet_outlined,
      primaryLabel: 'Add expense',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormField(
              label: 'Title',
              controller: _titleCtrl,
              prefixIcon: Icons.title_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Title is required'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Category',
              controller: _categoryCtrl,
              prefixIcon: Icons.category_outlined,
              hint: 'e.g. Utilities, Rent, Supplies',
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Amount (Rs)',
              controller: _amountCtrl,
              prefixIcon: Icons.payments_outlined,
              hint: '0',
              required: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
              ],
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || n <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'DATE',
                  style: DsType.label(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.xs + 2),
                AppButton.secondary(
                  label: fmt,
                  icon: Icons.calendar_today_rounded,
                  fullWidth: true,
                  onPressed: _pickDate,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
