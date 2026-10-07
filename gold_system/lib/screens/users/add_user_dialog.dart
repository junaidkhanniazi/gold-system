import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/permission_model.dart';
import '../../models/user_model.dart';
import '../../providers/branch_provider.dart';
import '../../providers/user_provider.dart';

/// Modern Atelier "Add user" dialog with the permission matrix preserved
/// 1-to-1 â€” same modules and same `Permission` payload as before.
class AddUserModal extends StatefulWidget {
  const AddUserModal({super.key});

  @override
  State<AddUserModal> createState() => _AddUserModalState();
}

class _AddUserModalState extends State<AddUserModal> {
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
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _busy = false;
  bool _showPassword = false;
  int? _homeBranchId;

  // module → { R, C, U, D } booleans
  final Map<String, Map<String, bool>> _perms = {
    for (final m in _modules)
      m: {'R': false, 'C': false, 'U': false, 'D': false},
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final bp = context.read<BranchProvider>();
      await bp.load();
      if (!mounted) return;
      setState(() {
        _homeBranchId = bp.activeBranchId ??
            (bp.branches.isNotEmpty
                ? (bp.branches.first.serverId ?? bp.branches.first.id)
                : null);
      });
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _usernameCtrl.dispose();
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
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      username: _usernameCtrl.text.trim(),
      password: _passwordCtrl.text,
      role: 'staff',
      createdOn: DateTime.now(),
      homeBranchId: _homeBranchId,
    );
    final success = await provider.createUserWithPermissions(user, perms);
    if (!mounted) return;
    setState(() => _busy = false);
    if (success) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('User created.')),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(provider.errorMessage ?? 'Failed to create user.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final branches = context.watch<BranchProvider>().branches;

    return AppDialogShell(
      title: 'Add user',
      subtitle:
          "Create staff or admin accounts and choose what each one can do.",
      icon: Icons.person_add_alt_1_rounded,
      maxWidth: 760,
      primaryLabel: 'Create user',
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
                        label: 'Password',
                        controller: _passwordCtrl,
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
                          onPressed: () => setState(
                            () => _showPassword = !_showPassword,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (v.length < 6) return 'At least 6 characters';
                          return null;
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  DropdownButtonFormField<int>(
                    value: _homeBranchId != null &&
                            branches.any((b) =>
                                (b.serverId ?? b.id) == _homeBranchId)
                        ? _homeBranchId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Branch *',
                      prefixIcon: Icon(Icons.storefront_outlined, size: 18),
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
                    onChanged: (v) => setState(() => _homeBranchId = v),
                    validator: (v) =>
                        v == null ? 'Branch is required' : null,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Permissions',
              description: 'Pick exactly what this user can do per module.',
              padding: EdgeInsets.zero,
              child: _PermissionMatrix(
                modules: _modules,
                perms: _perms,
                onChanged: (module, key, value) {
                  setState(() => _perms[module]![key] = value);
                },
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
