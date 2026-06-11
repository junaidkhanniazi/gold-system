import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/user_provider.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_account_settings_screen.dart';
import 'mobile_receipt_settings_screen.dart';
import 'mobile_shop_info_screen.dart';

/// Mobile settings HUB. Mirrors desktop's 5-tab settings page (Shop Info,
/// Receipt, Account, Subscription, Change Password) as a stacked list of
/// cards — each opening a dedicated screen.
class MobileShopSettingsScreen extends StatelessWidget {
  const MobileShopSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    final user = context.watch<UserProvider>();
    final sub = context.watch<SubscriptionProvider>();
    final isOwner = user.currentUser?.role.toLowerCase() == 'owner';
    final planLabel = sub.readOnlyLabel;

    return MobileScaffold(
      scaffoldKey: scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Shop Settings'),
      title: 'Settings',
      subtitle: 'Configure your workspace.',
      onMenu: () => scaffoldKey.currentState?.openDrawer(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          DsSpacing.md,
          DsSpacing.md,
          DsSpacing.md,
          DsSpacing.xxl,
        ),
        children: [
          _Section(label: 'Shop'),
          _SettingsTile(
            icon: Icons.storefront_outlined,
            title: 'Shop info',
            subtitle: 'Name, phone, address, currency',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MobileShopInfoScreen(),
              ),
            ),
          ),
          _SettingsTile(
            icon: Icons.receipt_long_outlined,
            title: 'Receipt customization',
            subtitle: 'Logo, header, footer, tax',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MobileReceiptSettingsScreen(),
              ),
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          _Section(label: 'Account'),
          _SettingsTile(
            icon: Icons.person_outline_rounded,
            title: 'Profile & password',
            subtitle: user.currentUser?.email ?? '—',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MobileAccountSettingsScreen(),
              ),
            ),
          ),
          if (isOwner) ...[
            const SizedBox(height: DsSpacing.md),
            _Section(label: 'Billing'),
            _SettingsTile(
              icon: Icons.workspace_premium_outlined,
              title: 'Subscription',
              subtitle: planLabel,
              trailingChip: _planChip(sub),
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.subscriptionManagementScreen,
              ),
            ),
          ],
        ],
      ),
    );
  }

  AppChip _planChip(SubscriptionProvider sub) {
    if (sub.isReadOnly) {
      return const AppChip(
        label: 'Read-only',
        tone: AppChipTone.warning,
        dense: true,
      );
    }
    return const AppChip(
      label: 'Active',
      tone: AppChipTone.success,
      dense: true,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xs,
        DsSpacing.sm,
        DsSpacing.xs,
        DsSpacing.xs,
      ),
      child: Text(
        label.toUpperCase(),
        style: DsType.label(color: DsColors.textSecondary)
            .copyWith(letterSpacing: 1.4),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingChip,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final AppChip? trailingChip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: DsRadius.lgR,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: DsColors.gold500.withValues(alpha: .12),
                    borderRadius: DsRadius.smR,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: DsColors.gold700),
                ),
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: DsType.bodyStrong()),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: DsType.small(color: DsColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (trailingChip != null) ...[
                  const SizedBox(width: DsSpacing.sm),
                  trailingChip!,
                ],
                const SizedBox(width: DsSpacing.xs),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: DsColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
