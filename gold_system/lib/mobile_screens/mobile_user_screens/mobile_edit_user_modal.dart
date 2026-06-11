import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/permission_model.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit staff user" bottom sheet.
class MobileEditUserModal extends StatefulWidget {
  const MobileEditUserModal({super.key, required this.user});

  final User user;

  @override
  State<MobileEditUserModal> createState() => _MobileEditUserModalState();
}

class _MobileEditUserModalState extends State<MobileEditUserModal> {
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
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _username;
  late final TextEditingController _password;
  bool _showPassword = false;
  bool _busy = false;
  bool _loadingPerms = true;

  late final Map<String, Map<String, bool>> _perms = {
    for (final m in _modules)
      m: {'R': false, 'C': false, 'U': false, 'D': false},
  };

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _username = TextEditingController(text: widget.user.username);
    _email = TextEditingController(text: widget.user.email);
    _password = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPerms());
  }

  Future<void> _loadPerms() async {
    if (!mounted) return;
    final provider = context.read<UserProvider>();
    final perms = await provider.getUserPermissions(widget.user.id!);
    for (final p in perms) {
      final moduleKey = _perms.keys.firstWhere(
        (k) => k.toLowerCase() == p.module.toLowerCase(),
        orElse: () => '',
      );
      if (moduleKey.isNotEmpty) {
        _perms[moduleKey]!['R'] = p.canRead;
        _perms[moduleKey]!['C'] = p.canCreate;
        _perms[moduleKey]!['U'] = p.canUpdate;
        _perms[moduleKey]!['D'] = p.canDelete;
      }
    }
    if (mounted) setState(() => _loadingPerms = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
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
              userId: widget.user.id!,
              module: e.key,
              canRead: e.value['R']!,
              canCreate: e.value['C']!,
              canUpdate: e.value['U']!,
              canDelete: e.value['D']!,
              createdOn: DateTime.now().toIso8601String(),
            ),
          )
          .toList();
      final updated = widget.user.copyWith(
        name: _name.text.trim(),
        username: _username.text.trim(),
        email: _email.text.trim(),
        password:
            _password.text.isEmpty ? widget.user.password : _password.text,
      );
      await context
          .read<UserProvider>()
          .updateUserWithPermissions(updated, perms);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('User updated.')),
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
      title: 'Edit staff user',
      subtitle: 'Adjust login details or permissions.',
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
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'New password (leave blank to keep current)',
              controller: _password,
              prefixIcon: Icons.lock_outline_rounded,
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
                if (v == null || v.isEmpty) return null;
                if (v.length < 6) return 'At least 6 characters';
                return null;
              },
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Permissions'),
            if (_loadingPerms)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: DsSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              )
            else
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
