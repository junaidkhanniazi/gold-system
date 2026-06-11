import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/karigar_model.dart';
import '../../providers/customer_provider.dart';

/// Numeric input with consistent decimal-only formatter. Use in add/edit
/// modals for weights, rates, amounts, percentages.
class ModalNumField extends StatelessWidget {
  const ModalNumField({
    super.key,
    required this.label,
    required this.controller,
    this.icon,
    this.required = false,
    this.autofocus = false,
    this.onChanged,
    this.helper,
  });

  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final bool required;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      hint: '0',
      prefixIcon: icon,
      required: required,
      autofocus: autofocus,
      helper: helper,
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

/// Customer picker dropdown with an inline "Quick add" button so the
/// operator can register a customer mid-flow.
class ModalCustomerPicker extends StatelessWidget {
  const ModalCustomerPicker({
    super.key,
    required this.value,
    required this.customers,
    required this.onChanged,
    required this.onQuickAdd,
    this.label = 'Customer',
    this.required = true,
  });

  final int? value;
  final List<CustomerModel> customers;
  final ValueChanged<int?> onChanged;
  final VoidCallback onQuickAdd;
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
                child: RichText(
                  text: TextSpan(
                    text: label.toUpperCase(),
                    style: DsType.label(color: DsColors.textSecondary),
                    children: [
                      if (required)
                        TextSpan(
                          text: '  *',
                          style: DsType.label(color: DsColors.danger),
                        ),
                    ],
                  ),
                ),
              ),
              DropdownButtonFormField<int>(
                initialValue: value,
                style: DsType.body(),
                decoration: const InputDecoration(
                  hintText: 'Pick a customer',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                ),
                isExpanded: true,
                items: [
                  for (final c in customers)
                    if (c.id != null)
                      DropdownMenuItem<int>(
                        value: c.id,
                        child: Text(
                          c.phone.isEmpty
                              ? c.name
                              : '${c.name} · ${c.phone}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                ],
                onChanged: onChanged,
              ),
            ],
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        AppButton.ghost(
          label: 'Quick add',
          icon: Icons.person_add_alt_1_rounded,
          onPressed: onQuickAdd,
        ),
      ],
    );
  }
}

/// Karigar picker — same pattern as ModalCustomerPicker but without
/// quick-add (karigars are managed in the Karigars screen).
class ModalKarigarPicker extends StatelessWidget {
  const ModalKarigarPicker({
    super.key,
    required this.value,
    required this.karigars,
    required this.onChanged,
    this.label = 'Karigar',
    this.required = false,
  });

  final int? value;
  final List<KarigarModel> karigars;
  final ValueChanged<int?> onChanged;
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
          child: RichText(
            text: TextSpan(
              text: label.toUpperCase(),
              style: DsType.label(color: DsColors.textSecondary),
              children: [
                if (required)
                  TextSpan(
                    text: '  *',
                    style: DsType.label(color: DsColors.danger),
                  ),
              ],
            ),
          ),
        ),
        DropdownButtonFormField<int>(
          initialValue: value,
          style: DsType.body(),
          decoration: const InputDecoration(
            hintText: 'Pick a karigar',
            prefixIcon: Icon(
              Icons.precision_manufacturing_outlined,
              size: 18,
            ),
          ),
          isExpanded: true,
          items: [
            for (final k in karigars)
              if (k.id != null)
                DropdownMenuItem<int>(
                  value: k.id,
                  child: Text(
                    k.name ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// A button-styled date picker that acts as a labeled form field.
class ModalDatePicker extends StatelessWidget {
  const ModalDatePicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.required = false,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final bool required;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
          child: RichText(
            text: TextSpan(
              text: label.toUpperCase(),
              style: DsType.label(color: DsColors.textSecondary),
              children: [
                if (required)
                  TextSpan(
                    text: '  *',
                    style: DsType.label(color: DsColors.danger),
                  ),
              ],
            ),
          ),
        ),
        AppButton.secondary(
          label: value != null ? fmt(value!) : 'Pick a date',
          icon: Icons.calendar_today_rounded,
          fullWidth: true,
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? DateTime.now(),
              firstDate: firstDate ?? DateTime(2020),
              lastDate:
                  lastDate ?? DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) onChanged(picked);
          },
        ),
      ],
    );
  }
}

/// A labeled dropdown that matches ModalCustomerPicker styling — used for
/// status pickers, purity selectors, etc.
class ModalChoiceField<T> extends StatelessWidget {
  const ModalChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.icon,
    this.required = false,
    this.hint = 'Pick one',
  });

  final String label;
  final T? value;
  final List<({T value, String label})> items;
  final ValueChanged<T?> onChanged;
  final IconData? icon;
  final bool required;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
          child: RichText(
            text: TextSpan(
              text: label.toUpperCase(),
              style: DsType.label(color: DsColors.textSecondary),
              children: [
                if (required)
                  TextSpan(
                    text: '  *',
                    style: DsType.label(color: DsColors.danger),
                  ),
              ],
            ),
          ),
        ),
        DropdownButtonFormField<T>(
          initialValue: value,
          style: DsType.body(),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon, size: 18),
          ),
          isExpanded: true,
          items: [
            for (final it in items)
              DropdownMenuItem<T>(
                value: it.value,
                child: Text(it.label),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Label/value row used in read-only "View …" dialogs. Renders the
/// label in a fixed-width column on the left and the value on the right.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 160,
    this.valueTone,
    this.valueBold = false,
  });

  final String label;
  final String value;
  final double labelWidth;
  final Color? valueTone;
  final bool valueBold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: valueBold
                  ? DsType.bodyStrong(color: valueTone)
                  : DsType.body(color: valueTone),
            ),
          ),
        ],
      ),
    );
  }
}

/// A bordered card that groups [DetailRow]s under a small heading. Used
/// by the read-only "View …" dialogs to break the body into sections.
class DetailGroup extends StatelessWidget {
  const DetailGroup({
    super.key,
    required this.title,
    required this.children,
    this.icon,
  });

  final String title;
  final List<Widget> children;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.lg),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: DsColors.gold600),
                const SizedBox(width: DsSpacing.xs),
              ],
              Text(title.toUpperCase(),
                  style: DsType.label(color: DsColors.textSecondary)),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

/// Inline "quick add customer" dialog. Returns the new customer (with a
/// `null` id since it's pre-load) so the host modal can refresh and
/// match by name+phone. Caller is expected to reload the customer list.
class QuickAddCustomerDialog extends StatefulWidget {
  const QuickAddCustomerDialog({super.key});

  @override
  State<QuickAddCustomerDialog> createState() => _QuickAddCustomerDialogState();
}

class _QuickAddCustomerDialogState extends State<QuickAddCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    final customer = CustomerModel(
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      createdOn: DateTime.now().toIso8601String(),
    );
    await context.read<CustomerProvider>().addCustomer(customer);
    if (!mounted) return;
    navigator.pop(customer);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Quick add customer',
      subtitle:
          'Name + phone is enough to start — full details later in Customers.',
      icon: Icons.person_add_alt_1_rounded,
      maxWidth: 460,
      primaryLabel: 'Add customer',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormField(
              label: 'Customer name',
              controller: _nameCtrl,
              prefixIcon: Icons.person_outline_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Phone',
              controller: _phoneCtrl,
              prefixIcon: Icons.call_outlined,
              required: true,
              keyboardType: TextInputType.phone,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Phone is required' : null,
            ),
          ],
        ),
      ),
    );
  }
}
