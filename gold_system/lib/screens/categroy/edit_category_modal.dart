import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';

/// Modern Atelier "Edit category" dialog.
class EditCategoryModal extends StatefulWidget {
  const EditCategoryModal({super.key, required this.category});

  final CategoryModel category;

  @override
  State<EditCategoryModal> createState() => _EditCategoryModalState();
}

class _EditCategoryModalState extends State<EditCategoryModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.category.name);
    _descCtrl = TextEditingController(text: widget.category.description);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await context.read<CategoryProvider>().updateCategory(
            widget.category.copyWith(
              name: _nameCtrl.text.trim(),
              description: _descCtrl.text.trim(),
              isSynced: 0,
            ),
          );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Category updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update category: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Edit category',
      subtitle: widget.category.name.isNotEmpty
          ? 'Editing ${widget.category.name}.'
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
              label: 'Name',
              controller: _nameCtrl,
              hint: 'e.g. Rings',
              prefixIcon: Icons.label_outline_rounded,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Description',
              controller: _descCtrl,
              hint: 'Optional short description',
              prefixIcon: Icons.notes_rounded,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
