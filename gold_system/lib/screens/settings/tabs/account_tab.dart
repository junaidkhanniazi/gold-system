import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../core/platform_helper.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/user_provider.dart';
import '../../../sync/sync_service.dart';
import 'change_password_dialog.dart';

/// "Account" tab inside the Shop Settings screen. Shows the signed-in user's
/// profile info and offers the change-password flow.
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    if (user == null) {
      return const Center(child: Text('Not signed in.'));
    }
    final initials = _initialsOf(user.name);
    final prettyRole = _prettyRole(user.role);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.all(DsSpacing.xxl),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [DsColors.gold300, DsColors.gold600],
                        ),
                        borderRadius: DsRadius.lgR,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: DsType.h2(color: DsColors.ink900),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.name, style: DsType.h2()),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style:
                                DsType.body(color: DsColors.textSecondary),
                          ),
                          const SizedBox(height: DsSpacing.sm),
                          Row(
                            children: [
                              AppChip(
                                label: prettyRole,
                                tone: AppChipTone.gold,
                                dense: true,
                                showDot: false,
                              ),
                              const SizedBox(width: DsSpacing.sm),
                              AppChip(
                                label: '@${user.username}',
                                tone: AppChipTone.neutral,
                                showDot: false,
                                dense: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DsSpacing.lg),
              AppCard(
                padding: const EdgeInsets.all(DsSpacing.xxl),
                child: Row(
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
                          Text('Password', style: DsType.h3()),
                          const SizedBox(height: 2),
                          Text(
                            'Rotate your sign-in password periodically. '
                            "You'll need your current password to confirm.",
                            style: DsType.small(
                              color: DsColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: DsSpacing.lg),
                    AppButton.secondary(
                      label: 'Change password',
                      icon: Icons.password_rounded,
                      onPressed: () => showDialog<bool>(
                        context: context,
                        builder: (_) => const ChangePasswordDialog(),
                      ),
                    ),
                  ],
                ),
              ),
              if (PlatformHelper.isDesktop) ...[
                const SizedBox(height: DsSpacing.lg),
                AppCard(
                  padding: const EdgeInsets.all(DsSpacing.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                            child: const Icon(Icons.sync_rounded,
                                size: 18, color: DsColors.gold700),
                          ),
                          const SizedBox(width: DsSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Device & Sync', style: DsType.h3()),
                                const SizedBox(height: 2),
                                Text(
                                  'Push local changes to the cloud now, or reset '
                                  'this device so a different shop can sign in. '
                                  'Synced data stays safe on the server.',
                                  style: DsType.small(
                                      color: DsColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: DsSpacing.lg),
                      Row(
                        children: [
                          AppButton.secondary(
                            label: 'Sync now',
                            icon: Icons.cloud_sync_rounded,
                            onPressed: () => _syncNow(context),
                          ),
                          const SizedBox(width: DsSpacing.md),
                          AppButton.secondary(
                            label: 'Reset device',
                            icon: Icons.restart_alt_rounded,
                            onPressed: () => _confirmReset(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: DsSpacing.lg),
              AppCard(
                variant: AppCardVariant.muted,
                padding: const EdgeInsets.all(DsSpacing.lg),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: DsColors.textSecondary,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Text(
                        'Your role determines what you can create, edit, '
                        'or delete. Ask the shop owner if you need broader access.',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Future<void> _syncNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Syncing…')));
    final cursor = await SyncService.syncAll();
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(cursor != null
          ? 'Sync complete.'
          : 'Sync unavailable (offline, not signed in, or plan has no online backup).'),
    ));
  }

  static Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset this device?'),
        content: const Text(
          'This wipes ALL local data on this device and unlinks it from the '
          'current shop so a different account can sign in. Data already synced '
          'stays safe on the server. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Reset device'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await context.read<UserProvider>().resetDevice();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  static String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  static String _prettyRole(String raw) {
    if (raw.isEmpty) return 'Member';
    return raw[0].toUpperCase() + raw.substring(1).toLowerCase();
  }
}
