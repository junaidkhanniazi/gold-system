import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';

/// Modern Atelier "Add expense" dialog.
class AddExpenseModal extends StatefulWidget {
  const AddExpenseModal({super.key});

  @override
  State<AddExpenseModal> createState() => _AddExpenseModalState();
}

class _AddExpenseModalState extends State<AddExpenseModal> {
  static const _categories = <String>[
    'Rent',
    'Utilities',
    'Salaries',
    'Marketing',
    'Inventory',
    'Maintenance',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String? _category;
  DateTime _expenseDate = DateTime.now();
  bool _busy = false;

  static final _dateFmt = DateFormat('d MMM yyyy');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _expenseDate = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a category.')),
      );
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await context.read<ExpenseProvider>().addExpense(
            ExpenseModel(
              title: _titleCtrl.text.trim(),
              category: _category,
              amount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
              expenseDate: _expenseDate.toIso8601String().split('T').first,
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
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to add expense: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Add expense',
      subtitle: 'Track shop spending against your monthly budget.',
      icon: Icons.money_off_outlined,
      primaryLabel: 'Save expense',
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
              hint: 'e.g. Electricity bill — April',
              prefixIcon: Icons.title_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Title is required'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormRow(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
                      child: RichText(
                        text: TextSpan(
                          text: 'CATEGORY',
                          style: DsType.label(color: DsColors.textSecondary),
                          children: [
                            TextSpan(
                              text: '  *',
                              style: DsType.label(color: DsColors.danger),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      style: DsType.body(),
                      decoration: const InputDecoration(
                        hintText: 'Pick a category',
                        prefixIcon: Icon(Icons.category_outlined, size: 18),
                      ),
                      items: [
                        for (final c in _categories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Pick a category' : null,
                    ),
                  ],
                ),
                AppFormField(
                  label: 'Amount',
                  controller: _amountCtrl,
                  hint: '0',
                  prefixIcon: Icons.attach_money_rounded,
                  required: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+(\.\d{0,2})?'),
                    ),
                  ],
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    if (n == null || n <= 0) return 'Enter an amount';
                    return null;
                  },
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
                  child: Text(
                    'DATE',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                ),
                AppButton.secondary(
                  label: _dateFmt.format(_expenseDate),
                  icon: Icons.calendar_today_rounded,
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
