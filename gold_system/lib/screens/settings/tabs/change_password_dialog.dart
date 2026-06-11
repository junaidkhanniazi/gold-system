import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/user_provider.dart';

/// Lets the currently-signed-in user change their own password.
/// Verifies the current password locally before saving.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _busy = false;
  String? _serverError;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _serverError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final provider = context.read<UserProvider>();
    final error = await provider.changePassword(
      currentPassword: _currentController.text,
      newPassword: _newController.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated.')),
      );
    } else {
      setState(() => _serverError = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DsColors.surface0,
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(DsSpacing.xxl),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: DsColors.gold50,
                        borderRadius: DsRadius.mdR,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: DsColors.gold700,
                      ),
                    ),
                    const SizedBox(width: DsSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Change password', style: DsType.h2()),
                          const SizedBox(height: 2),
                          Text(
                            'Pick something at least 8 characters long.',
                            style: DsType.small(color: DsColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.xxl),
                _PasswordField(
                  label: 'Current password',
                  controller: _currentController,
                  visible: _showCurrent,
                  onToggleVisibility: () =>
                      setState(() => _showCurrent = !_showCurrent),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Required' : null,
                  autofocus: true,
                ),
                const SizedBox(height: DsSpacing.md),
                _PasswordField(
                  label: 'New password',
                  controller: _newController,
                  visible: _showNew,
                  onToggleVisibility: () =>
                      setState(() => _showNew = !_showNew),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v.length < 8) return 'At least 8 characters';
                    return null;
                  },
                ),
                const SizedBox(height: DsSpacing.md),
                _PasswordField(
                  label: 'Confirm new password',
                  controller: _confirmController,
                  visible: _showConfirm,
                  onToggleVisibility: () =>
                      setState(() => _showConfirm = !_showConfirm),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v != _newController.text) {
                      return "Doesn't match the new password";
                    }
                    return null;
                  },
                ),
                if (_serverError != null) ...[
                  const SizedBox(height: DsSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DsSpacing.md,
                      vertical: DsSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: DsColors.dangerSoft,
                      borderRadius: DsRadius.mdR,
                      border: Border.all(
                        color: DsColors.danger.withValues(alpha: .25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: DsColors.danger,
                        ),
                        const SizedBox(width: DsSpacing.sm),
                        Expanded(
                          child: Text(
                            _serverError!,
                            style: DsType.small(color: DsColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: DsSpacing.xxl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton.ghost(
                      label: 'Cancel',
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    AppButton.primary(
                      label: 'Save password',
                      icon: Icons.check_rounded,
                      isLoading: _busy,
                      onPressed: _busy ? null : _save,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.visible,
    required this.onToggleVisibility,
    required this.validator,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController controller;
  final bool visible;
  final VoidCallback onToggleVisibility;
  final String? Function(String?) validator;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
          child: Text(
            label.toUpperCase(),
            style: DsType.label(color: DsColors.textSecondary),
          ),
        ),
        TextFormField(
          controller: controller,
          autofocus: autofocus,
          obscureText: !visible,
          autocorrect: false,
          enableSuggestions: false,
          style: DsType.body(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
            suffixIcon: IconButton(
              icon: Icon(
                visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
              ),
              onPressed: onToggleVisibility,
              tooltip: visible ? 'Hide' : 'Show',
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }
}
