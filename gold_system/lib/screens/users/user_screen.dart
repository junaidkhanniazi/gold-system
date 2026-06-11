import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_user_dialog.dart';
import 'edit_user_dialog.dart';

/// Modern Atelier Users management screen.
///
/// Behavior preserved:
/// • Init via `UserProvider.init() + getAllUsers()`.
/// • The signed-in owner is filtered out of the list (owners manage
///   themselves via Account tab in Shop Settings).
/// • `syncUnsyncedUsers()`, `deleteUser()`, Add / Edit modals — all use the
///   same provider methods as before.
/// • Permission guards keep the same `Settings` module + action mapping.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _exporter = ReportExportService();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<UserProvider>();
      await provider.init();
      await provider.getAllUsers();
    });
  }

  List<List<dynamic>> _toExportRows(List<User> rows) {
    return [
      const ['Name', 'Email', 'Role', 'Status'],
      ...rows.map((u) => [
            u.name,
            u.email,
            u.role,
            u.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<User> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportCSV('Users_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('CSV saved · ${file.path}')),
    );
  }

  Future<void> _exportPdf(List<User> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportPDF('Users_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('PDF saved · ${file.path}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();
    final currentUser = provider.currentUser;
    final all = currentUser != null
        ? provider.users.where((u) => u.id != currentUser.id).toList()
        : provider.users;

    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all.where((u) {
            return u.name.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q) ||
                u.username.toLowerCase().contains(q) ||
                u.role.toLowerCase().contains(q);
          }).toList();

    final total = all.length;
    final unsynced = all.where((u) => u.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Team & users',
          subtitle: total == 0
              ? 'No team members yet'
              : '$total user${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ' · all synced'}',
          actions: [
            ScreenGuides.users,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(filtered),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(filtered),
            ),
            PermissionGuard(
              module: 'Settings',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: provider.isLoading,
                onPressed: provider.isLoading
                    ? null
                    : () async {
                        await provider.syncUnsyncedUsers();
                        await provider.getAllUsers();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Settings',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add user',
                icon: Icons.person_add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddUserModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by name, email, username or role…',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<User>(
            rows: filtered,
            isLoading: provider.isLoading,
            initialSortColumn: 0,
            pageSize: 25,
            rowAccent: (u) => u.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No team members yet',
              body: 'Add staff or admins so they can sign in with their own '
                  'credentials and limited permissions.',
            ),
            columns: [
              AppTableColumn<User>(
                label: 'Name',
                flex: 3,
                sortBy: (u) => u.name.toLowerCase(),
                cell: (u) => _UserNameCell(user: u),
              ),
              AppTableColumn<User>(
                label: 'Username',
                flex: 2,
                sortBy: (u) => u.username.toLowerCase(),
                cell: (u) => Text(
                  u.username.isEmpty ? '—' : '@${u.username}',
                  style: DsType.mono(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<User>(
                label: 'Role',
                width: 130,
                sortBy: (u) => u.role.toLowerCase(),
                cell: (u) => _RoleChip(role: u.role),
              ),
              AppTableColumn<User>(
                label: 'Status',
                width: 110,
                cell: (u) => AppChip(
                  label: u.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: u.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<User>(
                label: '',
                width: 110,
                align: TextAlign.right,
                cell: (u) => _Actions(user: u, provider: provider),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// CELLS
// ════════════════════════════════════════════════════════════════════════
class _UserNameCell extends StatelessWidget {
  const _UserNameCell({required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(user.name);
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: DsColors.gold50,
            shape: BoxShape.circle,
            border: Border.all(color: DsColors.gold100, width: 1),
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: DsType.smallStrong(color: DsColors.gold800),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                user.name.isEmpty ? '—' : user.name,
                style: DsType.bodyStrong(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                user.email,
                style: DsType.small(color: DsColors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role});
  final String role;

  @override
  Widget build(BuildContext context) {
    final lower = role.toLowerCase();
    final AppChipTone tone;
    final String label;
    if (lower == 'owner' || lower == 'super-admin') {
      tone = AppChipTone.gold;
      label = 'Owner';
    } else if (lower == 'admin' || lower == 'manager') {
      tone = AppChipTone.info;
      label = lower == 'admin' ? 'Admin' : 'Manager';
    } else if (lower == 'staff' || lower == 'employee') {
      tone = AppChipTone.neutral;
      label = 'Staff';
    } else if (role.isEmpty) {
      tone = AppChipTone.neutral;
      label = '—';
    } else {
      tone = AppChipTone.neutral;
      label = role[0].toUpperCase() + role.substring(1).toLowerCase();
    }
    return AppChip(label: label, tone: tone, dense: true, showDot: false);
  }
}

// ════════════════════════════════════════════════════════════════════════
// ACTIONS
// ════════════════════════════════════════════════════════════════════════
class _Actions extends StatelessWidget {
  const _Actions({required this.user, required this.provider});

  final User user;
  final UserProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Settings',
          action: PermissionAction.update,
          child: RowIconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit user & permissions',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditUserModal(user: user),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Settings',
          action: PermissionAction.delete,
          child: RowIconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Remove user',
            tone: DsColors.danger,
            onTap: () async {
              final ok = await confirmDelete(
                context,
                title: 'Remove user?',
                body:
                    "${user.name} will lose access immediately. Their past activity stays in your records.",
                confirmLabel: 'Remove',
              );
              if (!ok) return;
              await provider.deleteUser(user.id!);
              await provider.getAllUsers();
            },
          ),
        ),
      ],
    );
  }
}
