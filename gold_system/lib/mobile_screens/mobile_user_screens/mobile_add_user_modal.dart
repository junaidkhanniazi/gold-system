import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/permission_model.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Create staff user" bottom sheet with permission
/// matrix per module.
class MobileAddUserModal extends StatefulWidget {
  const MobileAddUserModal({super.key});

  @override
  State<MobileAddUserModal> createState() => _MobileAddUserModalState();
}

class _MobileAddUserModalState extends State<MobileAddUserModal> {
  static const _modules = [
    'Dashboard',
    'Sales',
    'Inventory',
    'Customers',
    'Work',
    'Finance',
    'Settings',
  ];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;

  late final Map<String, Map<String, bool>> _perms = {
    for (final m in _modules)
      m: {'R': false, 'C': false, 'U': false, 'D': false},
  };

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _toggleAll(String module, bool v) {
    setState(() {
      for (final k in ['R', 'C', 'U', 'D']) {
        _perms[module]![k] = v;
      }
    });
  }

  bool _moduleAll(String module) => _perms[module]!.values.every((v) => v);

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final perms = _perms.entries
          .map(
            (e) => Permission(
              userId: 0,
              module: e.key,
              canRead: e.value['R']!,
              canCreate: e.value['C']!,
              canUpdate: e.value['U']!,
              canDelete: e.value['D']!,
              createdOn: DateTime.now().toIso8601String(),
            ),
          )
          .toList();
      final user = User(
        name: _name.text.trim(),
        email: _email.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
        role: 'staff',
        createdOn: DateTime.now(),
      );
      final ok = await context
          .read<UserProvider>()
          .createUserWithPermissions(user, perms);
      if (!mounted) return;
      if (ok) {
        navigator.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Staff user created.')),
        );
      } else {
        setState(() => _busy = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.read<UserProvider>().errorMessage ??
                  'Failed to create user.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      title: 'Create staff user',
      subtitle: 'Set login details, then pick what they can access.',
      icon: Icons.person_add_alt_1_outlined,
      primaryLabel: 'Create user',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section('Profile'),
            AppFormField(
              label: 'Full name',
              controller: _name,
              prefixIcon: Icons.person_outline_rounded,
              required: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Name is required'
                  : null,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Username',
              controller: _username,
              prefixIcon: Icons.tag_rounded,
              required: true,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return 'Username is required';
                if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
                  return 'Letters, numbers and _ only';
                }
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Email',
              controller: _email,
              prefixIcon: Icons.alternate_email_rounded,
              required: true,
              keyboardType: TextInputType.emailAddress,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return 'Email is required';
                if (!RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,4}$')
                    .hasMatch(value)) {
                  return 'Invalid email';
                }
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Password',
              controller: _password,
              prefixIcon: Icons.lock_outline_rounded,
              required: true,
              obscureText: !_showPassword,
              suffixIcon: IconButton(
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _showPassword = !_showPassword),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v.length < 6) return 'At least 6 characters';
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Permissions'),
            for (final module in _modules) ...[
              _PermissionRow(
                module: module,
                perms: _perms[module]!,
                allSelected: _moduleAll(module),
                onChange: (key, v) =>
                    setState(() => _perms[module]![key] = v),
                onToggleAll: (v) => _toggleAll(module, v),
              ),
              const SizedBox(height: DsSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.gold700),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.module,
    required this.perms,
    required this.allSelected,
    required this.onChange,
    required this.onToggleAll,
  });
  final String module;
  final Map<String, bool> perms;
  final bool allSelected;
  final void Function(String key, bool value) onChange;
  final ValueChanged<bool> onToggleAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.sm + 4),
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
              Expanded(child: Text(module, style: DsType.bodyStrong())),
              InkWell(
                onTap: () => onToggleAll(!allSelected),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: allSelected
                        ? DsColors.gold500.withValues(alpha: .18)
                        : DsColors.surface2,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    allSelected ? 'ALL ON' : 'TOGGLE ALL',
                    style: DsType.label(
                      color: allSelected
                          ? DsColors.gold700
                          : DsColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          Row(
            children: [
              _Check(
                label: 'READ',
                value: perms['R']!,
                onChanged: (v) => onChange('R', v),
              ),
              _Check(
                label: 'CREATE',
                value: perms['C']!,
                onChanged: (v) => onChange('C', v),
              ),
              _Check(
                label: 'UPDATE',
                value: perms['U']!,
                onChanged: (v) => onChange('U', v),
              ),
              _Check(
                label: 'DELETE',
                value: perms['D']!,
                onChanged: (v) => onChange('D', v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(8),
        child: Column(
          children: [
            Text(
              label,
              style: DsType.label(color: DsColors.textSecondary)
                  .copyWith(fontSize: 9),
            ),
            Checkbox(
              value: value,
              activeColor: DsColors.gold500,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: (v) => onChanged(v ?? false),
            ),
          ],
        ),
      ),
    );
  }
}
