import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';

/// Modern Atelier "Add category" dialog.
class AddCategoryModal extends StatefulWidget {
  const AddCategoryModal({super.key});

  @override
  State<AddCategoryModal> createState() => _AddCategoryModalState();
}

class _AddCategoryModalState extends State<AddCategoryModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _busy = false;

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
      final provider = context.read<CategoryProvider>();
      final ok = await provider.addCategory(
            CategoryModel(
              name: _nameCtrl.text.trim(),
              description: _descCtrl.text.trim(),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
      if (!mounted) return;
      if (!ok) {
        setState(() => _busy = false);
        messenger.showSnackBar(
          SnackBar(content: Text(provider.errorMessage ?? 'Failed to add category.')),
        );
        return;
      }
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Category added.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to add category: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Add category',
      subtitle: 'Group inventory items by type.',
      icon: Icons.category_outlined,
      primaryLabel: 'Create category',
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
