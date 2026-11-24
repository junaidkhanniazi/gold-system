import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../models/category_model.dart';
import '../../providers/category_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Create category" bottom sheet.
class MobileAddCategoryModal extends StatefulWidget {
  const MobileAddCategoryModal({super.key});

  @override
  State<MobileAddCategoryModal> createState() => _MobileAddCategoryModalState();
}

class _MobileAddCategoryModalState extends State<MobileAddCategoryModal> {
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
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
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
        const SnackBar(content: Text('Category created.')),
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
      title: 'Create category',
      subtitle: 'Group your jewellery by type, occasion or collection.',
      icon: Icons.category_outlined,
      primaryLabel: 'Create',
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
