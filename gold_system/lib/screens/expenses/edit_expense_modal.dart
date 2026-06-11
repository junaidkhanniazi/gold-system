import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';

/// Modern Atelier "Edit expense" dialog.
class EditExpenseModal extends StatefulWidget {
  const EditExpenseModal({super.key, required this.expense});

  final ExpenseModel expense;

  @override
  State<EditExpenseModal> createState() => _EditExpenseModalState();
}

class _EditExpenseModalState extends State<EditExpenseModal> {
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
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String? _category;
  late DateTime _expenseDate;
  bool _busy = false;

  static final _dateFmt = DateFormat('d MMM yyyy');

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.expense.title ?? '');
    _amountCtrl = TextEditingController(
      text: widget.expense.amount?.toString() ?? '',
    );
    final stored = widget.expense.category;
    _category = (stored == null || !_categories.contains(stored))
        ? (stored == null || stored.isEmpty ? null : 'Other')
        : stored;
    _expenseDate = DateTime.tryParse(widget.expense.expenseDate ?? '') ??
        DateTime.now();
  }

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
      await context.read<ExpenseProvider>().updateExpense(
            widget.expense.copyWith(
              title: _titleCtrl.text.trim(),
              category: _category,
              amount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
              expenseDate: _expenseDate.toIso8601String().split('T').first,
              isSynced: 0,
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
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update expense: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Edit expense',
      subtitle: (widget.expense.title ?? '').isNotEmpty
          ? 'Editing ${widget.expense.title}.'
          : null,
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
                      child: Text(
                        'CATEGORY',
                        style: DsType.label(color: DsColors.textSecondary),
                      ),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      style: DsType.body(),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.category_outlined, size: 18),
                      ),
                      items: [
                        for (final c in _categories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                    ),
                  ],
                ),
                AppFormField(
                  label: 'Amount',
                  controller: _amountCtrl,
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
