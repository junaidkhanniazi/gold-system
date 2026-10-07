import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/plan_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../../providers/user_provider.dart';
import '../mobile_auth_screens/mobile_login_screen.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile pricing plans screen.
class MobilePricingPlansScreen extends StatefulWidget {
  const MobilePricingPlansScreen({super.key});

  @override
  State<MobilePricingPlansScreen> createState() =>
      _MobilePricingPlansScreenState();
}

class _MobilePricingPlansScreenState extends State<MobilePricingPlansScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SubscriptionProvider>().fetchPlans();
    });
  }

  /// Escape hatch from a forced pricing screen: pop if possible, otherwise
  /// sign out to login (empty back stack means we were force-redirected here).
  Future<void> _handleExit() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    await context.read<UserProvider>().logout();
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return MobileScaffold(
      title: 'Pricing plans',
      subtitle: 'Pick the plan that fits your business.',
      onBack: () => _handleExit(),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          onPressed: () => _handleExit(),
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
      body: Consumer<SubscriptionProvider>(
        builder: (context, sub, _) {
          if (sub.isLoading && sub.plans.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (sub.plans.isEmpty) {
            return const EmptyState(
              icon: Icons.workspace_premium_outlined,
              title: 'No plans available',
              body: 'Check back later — plans will appear here.',
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              DsSpacing.md,
              DsSpacing.lg,
              DsSpacing.md,
              DsSpacing.xxl,
            ),
            child: Column(
              children: [
                Text('Choose your plan', style: DsType.h1()),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  'Select the plan that best fits your business.',
                  textAlign: TextAlign.center,
                  style: DsType.body(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.xl),
                for (var i = 0; i < sub.plans.length; i++) ...[
                  if (i > 0) const SizedBox(height: DsSpacing.md),
                  _PlanCard(
                    plan: sub.plans[i],
                    loading: sub.isLoading,
                    onUpgrade: () => _openUpgrade(sub.plans[i]),
                    branchSetupFee: sub.branchSetupFee,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _openUpgrade(PlanModel plan) {
    final sub = context.read<SubscriptionProvider>();
    final message = sub.serverMessage?.toLowerCase() ?? '';
    if (sub.isLocked && message.contains('pending')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your upgrade request is already pending approval.\n'
            'Please wait for admin confirmation.',
          ),
          backgroundColor: DsColors.warning,
        ),
      );
      return;
    }
    MobileSheetShell.show(
      context,
      isDismissible: false,
      builder: (_) => MobileUpgradePlanDialog(plan: plan),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.loading,
    required this.onUpgrade,
    required this.branchSetupFee,
  });
  final PlanModel plan;
  final bool loading;
  final VoidCallback onUpgrade;
  final double branchSetupFee;

  /// What the struck-through price saves, or 0 when there is no compare-at
  /// price (or it is not actually above the live price).
  double get _savings {
    final was = plan.compareAtPrice;
    if (was == null || was <= plan.price) return 0;
    return was - plan.price;
  }

  bool get _isFeatured => plan.id == 2;
  bool get _isHighlight => plan.id == 3;

  @override
  Widget build(BuildContext context) {
    final bg = _isFeatured ? DsColors.ink900 : DsColors.surface0;
    final primaryText = _isFeatured ? Colors.white : DsColors.textPrimary;
    final secondaryText =
        _isFeatured ? Colors.white70 : DsColors.textSecondary;
    final borderColor = _isFeatured
        ? DsColors.gold500
        : _isHighlight
            ? DsColors.gold500.withValues(alpha: .5)
            : DsColors.border;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: DsRadius.lgR,
        border: Border.all(
          color: borderColor,
          width: _isFeatured ? 2 : 1,
        ),
        boxShadow: _isFeatured
            ? [
                BoxShadow(
                  color: DsColors.gold500.withValues(alpha: .22),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isFeatured)
            _Badge(
              label: 'POPULAR',
              tone: DsColors.gold400,
              background: DsColors.gold500.withValues(alpha: .18),
            )
          else if (_isHighlight)
            _Badge(
              label: 'BEST VALUE',
              tone: DsColors.gold700,
              background: DsColors.gold100,
            ),
          const SizedBox(height: DsSpacing.sm),
          Text(plan.name, style: DsType.h3(color: primaryText)),
          const SizedBox(height: DsSpacing.xs),
          if (_savings > 0) ...[
            Row(
              children: [
                Text(
                  'Rs ${plan.compareAtPrice!.toStringAsFixed(0)}',
                  style: DsType.small(color: secondaryText).copyWith(
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                _Badge(
                  label: 'SAVE RS ${_savings.toStringAsFixed(0)}',
                  tone: _isFeatured ? DsColors.gold400 : DsColors.gold700,
                  background: _isFeatured
                      ? DsColors.gold500.withValues(alpha: .18)
                      : DsColors.gold100,
                ),
              ],
            ),
            const SizedBox(height: 2),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Rs ${plan.price.toStringAsFixed(0)}',
                style: DsType.display(color: primaryText),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '/ ${plan.durationDays} days',
                  style: DsType.small(color: secondaryText),
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          Divider(
            color: _isFeatured ? Colors.white24 : DsColors.divider,
            height: 1,
          ),
          const SizedBox(height: DsSpacing.md),
          _Feature(
            text: 'Offline-first desktop POS',
            color: primaryText,
            accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            text: plan.hasMobileApp
                ? 'Online mobile app'
                : 'Online mobile app (desktop only)',
            color: primaryText,
            accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
            dim: !plan.hasMobileApp,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            text: plan.hasOnlineBackup
                ? 'Daily online cloud backup and sync'
                : 'Cloud backup and sync',
            color: primaryText,
            accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
            dim: !plan.hasOnlineBackup,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            text: plan.hasMultiBranch
                ? 'Main branch plus up to ${plan.maxBranches - 1} extra '
                    'branch${plan.maxBranches - 1 == 1 ? '' : 'es'}'
                : 'Single branch only',
            color: primaryText,
            accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
            dim: !plan.hasMultiBranch,
          ),
          if (plan.hasMultiBranch && branchSetupFee > 0) ...[
            const SizedBox(height: DsSpacing.sm),
            _Feature(
              text: 'Rs ${branchSetupFee.toStringAsFixed(0)} one-time setup, '
                  'charged per extra branch',
              color: primaryText,
              accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
              dim: true,
            ),
          ],
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            text: '${plan.durationDays} days billing cycle',
            color: primaryText,
            accent: _isFeatured ? DsColors.gold400 : DsColors.gold500,
          ),
          const SizedBox(height: DsSpacing.lg),
          _isFeatured
              ? AppButton.primary(
                  label: 'Upgrade now',
                  icon: Icons.workspace_premium_outlined,
                  isLoading: loading,
                  onPressed: loading ? null : onUpgrade,
                  fullWidth: true,
                )
              : AppButton.secondary(
                  label: 'Upgrade now',
                  icon: Icons.workspace_premium_outlined,
                  isLoading: loading,
                  onPressed: loading ? null : onUpgrade,
                  fullWidth: true,
                ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.tone,
    required this.background,
  });
  final String label;
  final Color tone;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: DsType.label(color: tone).copyWith(letterSpacing: 1.4),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.text,
    required this.color,
    required this.accent,
    this.dim = false,
  });
  final String text;
  final Color color;
  final Color accent;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          dim ? Icons.remove_circle_outline : Icons.check_circle_rounded,
          size: 15,
          color: dim ? color.withValues(alpha: .35) : accent,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: DsType.body(
              color: dim ? color.withValues(alpha: .55) : color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Modern Atelier mobile upgrade dialog — bank info + screenshot upload.
class MobileUpgradePlanDialog extends StatefulWidget {
  const MobileUpgradePlanDialog({super.key, required this.plan});

  final PlanModel plan;

  @override
  State<MobileUpgradePlanDialog> createState() =>
      _MobileUpgradePlanDialogState();
}

class _MobileUpgradePlanDialogState extends State<MobileUpgradePlanDialog> {
  File? _selectedFile;
  bool _submitting = false;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg'],
    );
    if (result != null && result.files.single.path != null && mounted) {
      setState(() => _selectedFile = File(result.files.single.path!));
    }
  }

  Future<void> _submit() async {
    if (_selectedFile == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final subProvider = context.read<SubscriptionProvider>();
    setState(() => _submitting = true);
    final success = await subProvider.requestUpgrade(
      planId: widget.plan.id.toString(),
      filePath: _selectedFile!.path,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (success) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Upgrade request sent — admin will verify shortly.'),
          backgroundColor: DsColors.success,
        ),
      );
      navigator.pushReplacement(
        MaterialPageRoute(builder: (_) => const MobileLoginScreen()),
      );
    } else {
      // Surface WHY it failed instead of silently doing nothing — this is what
      // made "Submit request" look like a no-op when the call errored.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            subProvider.errorMessage ??
                'Could not submit your request. Check your connection and try again.',
          ),
          backgroundColor: DsColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      title: 'Upgrade to ${widget.plan.name}',
      subtitle:
          'Rs ${widget.plan.price.toStringAsFixed(0)} · ${widget.plan.durationDays} days · pay via bank transfer.',
      icon: Icons.workspace_premium_outlined,
      primaryLabel: 'Submit request',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _submitting,
      onPrimary:
          (_selectedFile == null || _submitting) ? null : _submit,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(DsSpacing.md),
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
                    const Icon(
                      Icons.account_balance_outlined,
                      color: DsColors.gold600,
                      size: 16,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Text(
                      'Bank details',
                      style: DsType.bodyStrong(),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.sm),
                _DetailRow(label: 'Bank', value: 'Meezan Bank'),
                _CopyableRow(label: 'Account', value: '03350112918416'),
                _CopyableRow(label: 'IBAN', value: 'PK09MEZN0003350112918416'),
                const Divider(color: DsColors.divider, height: DsSpacing.md),
                _DetailRow(label: 'Company', value: 'GOFTECH'),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.lg),
          Text(
            'PAYMENT SCREENSHOT',
            style: DsType.label(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.xs + 2),
          Text(
            'Transfer the amount, then upload your transaction proof.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.sm),
          InkWell(
            onTap: _pickFile,
            borderRadius: DsRadius.lgR,
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: DsColors.surface0,
                borderRadius: DsRadius.lgR,
                border: Border.all(
                  color: DsColors.gold500.withValues(alpha: .4),
                  width: 1.2,
                ),
              ),
              child: _selectedFile == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: DsColors.gold500.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: DsColors.gold600,
                          ),
                        ),
                        const SizedBox(height: DsSpacing.sm),
                        Text(
                          'Tap to select transaction proof',
                          style: DsType.smallStrong(),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: DsRadius.lgR,
                      child: Image.file(_selectedFile!, fit: BoxFit.cover),
                    ),
            ),
          ),
          if (_selectedFile != null)
            Padding(
              padding: const EdgeInsets.only(top: DsSpacing.sm),
              child: Center(
                child: TextButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Change image'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: DsType.label(color: DsColors.textSecondary),
          ),
          Text(value, style: DsType.smallStrong()),
        ],
      ),
    );
  }
}

class _CopyableRow extends StatelessWidget {
  const _CopyableRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: DsType.label(color: DsColors.textSecondary),
          ),
          Row(
            children: [
              Text(
                value,
                style: DsType.mono(color: DsColors.textPrimary)
                    .copyWith(fontSize: 12),
              ),
              IconButton(
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 14,
                  color: DsColors.gold600,
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: value));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$label copied.'),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
                padding: const EdgeInsets.only(left: 4),
                constraints: const BoxConstraints(),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
