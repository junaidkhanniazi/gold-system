import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../providers/user_provider.dart';
import '../widgets/mobile_kit.dart';

/// Bottom-sheet equivalent of desktop `ChangePasswordDialog`.
class MobileChangePasswordSheet extends StatefulWidget {
  const MobileChangePasswordSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return MobileSheetShell.show<bool>(
      context,
      builder: (_) => const MobileChangePasswordSheet(),
    );
  }

  @override
  State<MobileChangePasswordSheet> createState() =>
      _MobileChangePasswordSheetState();
}

class _MobileChangePasswordSheetState
    extends State<MobileChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _busy = false;
  String? _serverError;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _serverError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<UserProvider>();
    final error = await provider.changePassword(
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      nav.pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Password updated.')),
      );
    } else {
      setState(() => _serverError = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      icon: Icons.lock_reset_rounded,
      title: 'Change password',
      subtitle: 'Pick something at least 8 characters long.',
      primaryLabel: 'Save password',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      onSecondary: _busy ? null : () => Navigator.pop(context),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormField(
              label: 'Current password',
              controller: _currentCtrl,
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: !_showCurrent,
              required: true,
              suffixIcon: IconButton(
                icon: Icon(
                  _showCurrent
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _showCurrent = !_showCurrent),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'New password',
              controller: _newCtrl,
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: !_showNew,
              required: true,
              suffixIcon: IconButton(
                icon: Icon(
                  _showNew
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () => setState(() => _showNew = !_showNew),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v.length < 8) return 'At least 8 characters';
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Confirm new password',
              controller: _confirmCtrl,
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: !_showConfirm,
              required: true,
              suffixIcon: IconButton(
                icon: Icon(
                  _showConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _showConfirm = !_showConfirm),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v != _newCtrl.text) return "Doesn't match";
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
                    const Icon(Icons.error_outline_rounded,
                        size: 16, color: DsColors.danger),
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
          ],
        ),
      ),
    );
  }
}
