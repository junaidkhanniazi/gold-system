import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../providers/user_provider.dart';
import 'mobile_change_password_sheet.dart';

/// Mobile account settings screen — read-only profile + change password
/// + sign-out. Mirrors desktop's `AccountTab`.
class MobileAccountSettingsScreen extends StatelessWidget {
  const MobileAccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final current = user.currentUser;
    return Scaffold(
      backgroundColor: DsColors.surface1,
      appBar: AppBar(
        backgroundColor: DsColors.ink900,
        foregroundColor: Colors.white,
        title:
            Text('Profile & password', style: DsType.h3(color: Colors.white)),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          DsSpacing.md,
          DsSpacing.md,
          DsSpacing.md,
          DsSpacing.xxl,
        ),
        children: [
          AppCard(
            padding: const EdgeInsets.all(DsSpacing.md + 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: DsColors.gold500.withValues(alpha: .14),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _initials(current?.name),
                        style: DsType.h2(color: DsColors.gold700),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            current?.name ?? 'Unknown',
                            style: DsType.h3(),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (current?.role ?? '—').toUpperCase(),
                            style: DsType.smallStrong(color: DsColors.gold700)
                                .copyWith(letterSpacing: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.md),
                const Divider(height: 1, color: DsColors.divider),
                const SizedBox(height: DsSpacing.md),
                _ReadOnlyRow(
                  icon: Icons.alternate_email_rounded,
                  label: 'Email',
                  value: current?.email ?? '—',
                ),
                _ReadOnlyRow(
                  icon: Icons.badge_outlined,
                  label: 'Username',
                  value: current?.username ?? '—',
                ),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          AppCard(
            padding: const EdgeInsets.all(DsSpacing.md + 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Security', style: DsType.h3()),
                const SizedBox(height: 2),
                Text(
                  'Keep your account safe.',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.md),
                AppButton.ghost(
                  label: 'Change password',
                  icon: Icons.lock_reset_rounded,
                  fullWidth: true,
                  onPressed: () =>
                      MobileChangePasswordSheet.show(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          AppButton.danger(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            fullWidth: true,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              await context.read<UserProvider>().logout();
              messenger.showSnackBar(
                const SnackBar(content: Text('Signed out.')),
              );
              nav.pushNamedAndRemoveUntil(
                AppRoutes.login,
                (_) => false,
              );
            },
          ),
          const SizedBox(height: DsSpacing.md),
          AppButton.ghost(
            label: 'Reset device',
            icon: Icons.restart_alt_rounded,
            fullWidth: true,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              final userProv = context.read<UserProvider>();
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Reset this device?'),
                  content: const Text(
                    'Unlinks this device from the current shop so a different '
                    'account can sign in. This signs you out.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await userProv.resetDevice();
              messenger.showSnackBar(
                const SnackBar(content: Text('Device reset.')),
              );
              nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
            },
          ),
        ],
      ),
    );
  }

  static String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: DsColors.textSecondary),
          const SizedBox(width: DsSpacing.sm),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary)
                  .copyWith(letterSpacing: 1.2),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: DsType.body(),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
