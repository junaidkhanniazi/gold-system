import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_user_modal.dart';
import 'mobile_edit_user_modal.dart';

/// Modern Atelier mobile staff/users list.
class MobileUsersScreen extends StatefulWidget {
  const MobileUsersScreen({super.key});

  @override
  State<MobileUsersScreen> createState() => _MobileUsersScreenState();
}

class _MobileUsersScreenState extends State<MobileUsersScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.toLowerCase().trim());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<UserProvider>();
      if (provider.users.isEmpty) provider.getAllUsers();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();
    final users = _query.isEmpty
        ? provider.users
        : provider.users.where((u) {
            return u.name.toLowerCase().contains(_query) ||
                u.email.toLowerCase().contains(_query) ||
                u.role.toLowerCase().contains(_query);
          }).toList();

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Users'),
      title: 'Staff management',
      subtitle: '${users.length} accounts',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Settings',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddUserModal(),
          ),
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text('Add staff', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              controller: _searchCtrl,
              style: DsType.body(),
              decoration: const InputDecoration(
                hintText: 'Search by name, email or role…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.getAllUsers(),
                    child: users.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.people_outline_rounded,
                                title: 'No staff yet',
                                body: 'Tap "Add staff" to create the first '
                                    'staff account.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl + 56,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: users.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              return _UserCard(
                                user: users[index],
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) => MobileEditUserModal(
                                    user: users[index],
                                  ),
                                ),
                                onDelete: () => _confirmDelete(
                                  users[index].id!,
                                  provider,
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, UserProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Remove staff', style: DsType.h3()),
        content: Text(
          'This will permanently delete this user account. Proceed?',
          style: DsType.body(),
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.danger(
            label: 'Delete',
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              Navigator.pop(context);
              await provider.deleteUser(id);
              await provider.getAllUsers();
            },
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.onEdit,
    required this.onDelete,
  });
  final User user;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isOwner = user.role.toLowerCase() == 'owner';
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .14),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  user.name.isEmpty
                      ? '?'
                      : user.name[0].toUpperCase(),
                  style: DsType.h3(color: DsColors.gold700),
                ),
              ),
              const SizedBox(width: DsSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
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
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isOwner
                      ? DsColors.gold500.withValues(alpha: .18)
                      : DsColors.surface2,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  user.role.toUpperCase(),
                  style: DsType.label(
                    color: isOwner
                        ? DsColors.gold700
                        : DsColors.textSecondary,
                  ),
                ),
              ),
              if (!isOwner)
                Row(
                  children: [
                    PermissionGuard(
                      module: 'Settings',
                      action: PermissionAction.update,
                      child: _ActionIcon(
                        icon: Icons.edit_outlined,
                        tone: DsColors.gold700,
                        onTap: onEdit,
                      ),
                    ),
                    const SizedBox(width: 6),
                    PermissionGuard(
                      module: 'Settings',
                      action: PermissionAction.delete,
                      child: _ActionIcon(
                        icon: Icons.delete_outline_rounded,
                        tone: DsColors.danger,
                        onTap: onDelete,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: tone, size: 18),
      ),
    );
  }
}
