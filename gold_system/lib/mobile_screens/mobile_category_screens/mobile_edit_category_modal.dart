import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit category" bottom sheet.
class MobileEditCategoryModal extends StatefulWidget {
  const MobileEditCategoryModal({super.key, required this.category});

  final CategoryModel category;

  @override
  State<MobileEditCategoryModal> createState() =>
      _MobileEditCategoryModalState();
}

class _MobileEditCategoryModalState extends State<MobileEditCategoryModal> {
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
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await context.read<CategoryProvider>().updateCategory(
            widget.category.copyWith(
              name: _nameCtrl.text.trim(),
              description: _descCtrl.text.trim(),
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
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      title: 'Edit category',
      subtitle: 'Rename or update the description.',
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
              label: 'Category name',
              controller: _nameCtrl,
              prefixIcon: Icons.category_outlined,
              required: true,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Name is required'
                  : null,
            ),
            const SizedBox(height: 16),
            AppFormField(
              label: 'Description',
              controller: _descCtrl,
              prefixIcon: Icons.description_outlined,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
    );
  }
}
