import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit expense" bottom sheet.
class MobileEditExpenseModal extends StatefulWidget {
  const MobileEditExpenseModal({super.key, required this.expense});

  final ExpenseModel expense;

  @override
  State<MobileEditExpenseModal> createState() => _MobileEditExpenseModalState();
}

class _MobileEditExpenseModalState extends State<MobileEditExpenseModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _amountCtrl;
  late DateTime _date;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.expense.title ?? '');
    _categoryCtrl =
        TextEditingController(text: widget.expense.category ?? '');
    _amountCtrl = TextEditingController(
      text: widget.expense.amount?.toString() ?? '',
    );
    _date = DateTime.tryParse(widget.expense.expenseDate ?? '') ??
        DateTime.now();
  }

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
      await context.read<ExpenseProvider>().updateExpense(
            widget.expense.copyWith(
              title: _titleCtrl.text.trim(),
              category: _categoryCtrl.text.trim(),
              amount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
              expenseDate: _date.toIso8601String().split('T').first,
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Expense updated.')),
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
      title: 'Edit expense',
      subtitle: 'Adjust the entry — bookkeeping stays accurate.',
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
            AppFormField(
              label: 'Title',
              controller: _titleCtrl,
              prefixIcon: Icons.title_rounded,
              required: true,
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
