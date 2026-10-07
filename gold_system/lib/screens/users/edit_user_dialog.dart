import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/permission_model.dart';
import '../../models/user_model.dart';
import '../../providers/branch_provider.dart';
import '../../providers/user_provider.dart';

/// Modern Atelier "Edit user" dialog. Pre-fills the user's existing
/// permissions and pushes the new ones via `updateUserWithPermissions`.
class EditUserModal extends StatefulWidget {
  const EditUserModal({super.key, required this.user});

  final User user;

  @override
  State<EditUserModal> createState() => _EditUserModalState();
}

class _EditUserModalState extends State<EditUserModal> {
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
  late final TextEditingController _nameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _emailCtrl;
  final _passwordCtrl = TextEditingController();

  bool _busy = false;
  bool _showPassword = false;
  bool _loadingPerms = true;
  int? _homeBranchId;

  final Map<String, Map<String, bool>> _perms = {
    for (final m in _modules)
      m: {'R': false, 'C': false, 'U': false, 'D': false},
  };

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.name);
    _usernameCtrl = TextEditingController(text: widget.user.username);
    _emailCtrl = TextEditingController(text: widget.user.email);
    _homeBranchId = widget.user.homeBranchId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<BranchProvider>().load();
      if (!mounted) return;
      await _loadPermissions();
    });
  }

  Future<void> _loadPermissions() async {
    final provider = context.read<UserProvider>();
    final perms = await provider.getUserPermissions(widget.user.id!);
    if (!mounted) return;
    for (final p in perms) {
      final moduleKey = _perms.keys.firstWhere(
        (k) => k.toLowerCase() == p.module.toLowerCase(),
        orElse: () => '',
      );
      if (moduleKey.isEmpty) continue;
      _perms[moduleKey]!['R'] = p.canRead;
      _perms[moduleKey]!['C'] = p.canCreate;
      _perms[moduleKey]!['U'] = p.canUpdate;
      _perms[moduleKey]!['D'] = p.canDelete;
    }
    setState(() => _loadingPerms = false);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _toggleAll(String module, bool value) {
    setState(() {
      for (final k in ['R', 'C', 'U', 'D']) {
        _perms[module]![k] = value;
      }
    });
  }

  bool _moduleAllSelected(String module) =>
      _perms[module]!.values.every((v) => v);

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_homeBranchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a branch for this user.')),
      );
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final provider = context.read<UserProvider>();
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
      name: _nameCtrl.text.trim(),
      username: _usernameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text.isEmpty
          ? widget.user.password
          : _passwordCtrl.text,
      homeBranchId: _homeBranchId,
    );
    final success = await provider.updateUserWithPermissions(updated, perms);
    if (!mounted) return;
    setState(() => _busy = false);
    if (success) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('User updated.')),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(provider.errorMessage ?? 'Failed to update user.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingPerms) {
      return Dialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
        child: const SizedBox(
          width: 480,
          height: 200,
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }
    return AppDialogShell(
      title: 'Edit user',
      subtitle: widget.user.name.isNotEmpty
          ? 'Editing ${widget.user.name}. Leave password blank to keep the current one.'
          : 'Leave password blank to keep the current one.',
      icon: Icons.edit_outlined,
      maxWidth: 760,
      primaryLabel: 'Save changes',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormSection(
              title: 'Profile',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppFormRow(
                    children: [
                      AppFormField(
                        label: 'Full name',
                        controller: _nameCtrl,
                        prefixIcon: Icons.person_outline_rounded,
                        required: true,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                      AppFormField(
                        label: 'Username',
                        controller: _usernameCtrl,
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
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      AppFormField(
                        label: 'Email',
                        controller: _emailCtrl,
                        prefixIcon: Icons.alternate_email_rounded,
                        required: true,
                        keyboardType: TextInputType.emailAddress,
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(RegExp(r'\s')),
                        ],
                        validator: (v) {
                          final value = (v ?? '').trim();
                          if (value.isEmpty) return 'Email is required';
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                              .hasMatch(value)) {
                            return 'Invalid email';
                          }
                          return null;
                        },
                      ),
                      AppFormField(
                        label: 'New password',
                        controller: _passwordCtrl,
                        prefixIcon: Icons.lock_outline_rounded,
                        helper: 'Leave blank to keep the current password',
                        obscureText: !_showPassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _showPassword = !_showPassword,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return null;
                          if (v.length < 6) return 'At least 6 characters';
                          return null;
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  Builder(
                    builder: (context) {
                      final branches =
                          context.watch<BranchProvider>().branches;
                      return DropdownButtonFormField<int>(
                        value: _homeBranchId != null &&
                                branches.any((b) =>
                                    (b.serverId ?? b.id) == _homeBranchId)
                            ? _homeBranchId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Branch *',
                          prefixIcon:
                              Icon(Icons.storefront_outlined, size: 18),
                          helperText: 'Staff can only access this branch.',
                        ),
                        items: branches
                            .map(
                              (b) => DropdownMenuItem<int>(
                                value: b.serverId ?? b.id,
                                child: Text(b.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _homeBranchId = v),
                        validator: (v) =>
                            v == null ? 'Branch is required' : null,
                      );
                    },
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Permissions',
              padding: EdgeInsets.zero,
              child: _PermissionMatrix(
                modules: _modules,
                perms: _perms,
                onChanged: (m, k, v) =>
                    setState(() => _perms[m]![k] = v),
                onToggleAll: _toggleAll,
                moduleAllSelected: _moduleAllSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionMatrix extends StatelessWidget {
  const _PermissionMatrix({
    required this.modules,
    required this.perms,
    required this.onChanged,
    required this.onToggleAll,
    required this.moduleAllSelected,
  });

  final List<String> modules;
  final Map<String, Map<String, bool>> perms;
  final void Function(String module, String key, bool value) onChanged;
  final void Function(String module, bool value) onToggleAll;
  final bool Function(String module) moduleAllSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: DsColors.border, width: 1),
        borderRadius: DsRadius.mdR,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.md,
              vertical: DsSpacing.sm,
            ),
            decoration: const BoxDecoration(
              color: DsColors.surface2,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'MODULE',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                ),
                _Th('READ'),
                _Th('CREATE'),
                _Th('UPDATE'),
                _Th('DELETE'),
                _Th('ALL'),
              ],
            ),
          ),
          for (var i = 0; i < modules.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.md,
                vertical: DsSpacing.xs,
              ),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(
                        top: BorderSide(color: DsColors.divider, width: 1),
                      ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(modules[i], style: DsType.bodyStrong()),
                  ),
                  _Box(
                    value: perms[modules[i]]!['R']!,
                    onChanged: (v) => onChanged(modules[i], 'R', v),
                  ),
                  _Box(
                    value: perms[modules[i]]!['C']!,
                    onChanged: (v) => onChanged(modules[i], 'C', v),
                  ),
                  _Box(
                    value: perms[modules[i]]!['U']!,
                    onChanged: (v) => onChanged(modules[i], 'U', v),
                  ),
                  _Box(
                    value: perms[modules[i]]!['D']!,
                    onChanged: (v) => onChanged(modules[i], 'D', v),
                  ),
                  _Box(
                    value: moduleAllSelected(modules[i]),
                    onChanged: (v) => onToggleAll(modules[i], v),
                    accent: true,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Th extends StatelessWidget {
  const _Th(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(label, style: DsType.label(color: DsColors.textSecondary)),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.value,
    required this.onChanged,
    this.accent = false,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Checkbox(
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          activeColor: accent ? DsColors.gold700 : DsColors.gold500,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
