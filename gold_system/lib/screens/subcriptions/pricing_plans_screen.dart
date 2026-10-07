import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/plan_model.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/user_provider.dart';
import '../auth_screens/login_screen.dart';

/// Modern Atelier pricing screen — one card per plan, gold accent on the
/// featured tier, upgrade flow opens [UpgradePlanDialog].
class PricingPlansScreen extends StatefulWidget {
  const PricingPlansScreen({super.key});

  @override
  State<PricingPlansScreen> createState() => _PricingPlansScreenState();
}

class _PricingPlansScreenState extends State<PricingPlansScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SubscriptionProvider>().fetchPlans();
    });
  }

  /// Back/exit handler. If we arrived here from inside the app there's a route
  /// to pop. But when the app *forces* this screen (trial over / no active
  /// plan) it uses pushReplacement, leaving an empty back stack — so a plain
  /// pop does nothing and the user feels trapped. In that case the only safe
  /// exit is to sign out back to the login screen.
  Future<void> _handleBack() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    await context.read<UserProvider>().logout();
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  /// Always sign out to the login screen — the guaranteed escape hatch from a
  /// forced pricing screen.
  Future<void> _handleLogout() async {
    final navigator = Navigator.of(context);
    await context.read<UserProvider>().logout();
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  void _openUpgrade(PlanModel plan) {
    final subProvider = context.read<SubscriptionProvider>();
    final message = subProvider.serverMessage?.toLowerCase() ?? '';
    if (subProvider.isLocked && message.contains('pending')) {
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
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: DsColors.scrim,
      builder: (_) => UpgradePlanDialog(plan: plan),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DsColors.surface1,
      body: SafeArea(
        child: Column(
          children: [
            _PricingHeader(
              onBack: () => _handleBack(),
              onLogout: () => _handleLogout(),
            ),
            Expanded(
              child: Consumer<SubscriptionProvider>(
                builder: (context, sub, _) {
                  if (sub.isLoading && sub.plans.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (sub.plans.isEmpty) {
                    return const Center(
                      child: EmptyState(
                        icon: Icons.workspace_premium_outlined,
                        title: 'No plans available',
                        body: 'Check back later — plans will appear here.',
                      ),
                    );
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DsSpacing.xxl,
                      vertical: DsSpacing.xl,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: Column(
                          children: [
                            Text('Choose your plan', style: DsType.h1()),
                            const SizedBox(height: DsSpacing.xs),
                            Text(
                              'Select the plan that best fits your business.',
                              style: DsType.body(
                                color: DsColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: DsSpacing.xxl),
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < sub.plans.length; i++) ...[
                                    if (i > 0)
                                      const SizedBox(width: DsSpacing.lg),
                                    Expanded(
                                      child: _PlanCard(
                                        plan: sub.plans[i],
                                        loading: sub.isLoading,
                                        onUpgrade: () =>
                                            _openUpgrade(sub.plans[i]),
                                        branchSetupFee: sub.branchSetupFee,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PricingHeader extends StatelessWidget {
  const _PricingHeader({required this.onBack, required this.onLogout});
  final VoidCallback onBack;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onBack,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: DsColors.gold500.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.workspace_premium_outlined,
              color: DsColors.gold400,
              size: 16,
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          Text(
            'SUBSCRIPTION',
            style: DsType.label(color: Colors.white).copyWith(
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onLogout,
            icon: const Icon(
              Icons.logout_rounded,
              color: Colors.white,
              size: 16,
            ),
            label: Text(
              'Sign out',
              style: DsType.small(color: Colors.white),
            ),
          ),
        ],
      ),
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
    final secondaryText = _isFeatured
        ? Colors.white70
        : DsColors.textSecondary;
    final borderColor = _isFeatured
        ? DsColors.gold500
        : _isHighlight
            ? DsColors.gold500.withValues(alpha: .5)
            : DsColors.border;
    final borderWidth = _isFeatured ? 2.0 : (_isHighlight ? 1.5 : 1.0);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: DsRadius.xlR,
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: _isFeatured
            ? [
                BoxShadow(
                  color: DsColors.gold500.withValues(alpha: .22),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(DsSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
              )
            else
              const SizedBox(height: 22),
            const SizedBox(height: DsSpacing.md),
            Text(
              plan.name,
              style: DsType.h3(color: primaryText),
            ),
            const SizedBox(height: DsSpacing.sm),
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
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '/ ${plan.durationDays} days',
                    style: DsType.small(color: secondaryText),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
            Divider(
              color: _isFeatured ? Colors.white24 : DsColors.divider,
              height: 1,
            ),
            const SizedBox(height: DsSpacing.lg),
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
            const SizedBox(height: DsSpacing.xl),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: _isFeatured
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
            ),
          ],
        ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: DsType.label(color: tone).copyWith(letterSpacing: 1.4),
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

/// Modern Atelier upgrade dialog — payment instructions on the left,
/// screenshot upload on the right.
class UpgradePlanDialog extends StatefulWidget {
  const UpgradePlanDialog({super.key, required this.plan});

  final PlanModel plan;

  @override
  State<UpgradePlanDialog> createState() => _UpgradePlanDialogState();
}

class _UpgradePlanDialogState extends State<UpgradePlanDialog> {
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
    setState(() => _submitting = true);
    final success = await context.read<SubscriptionProvider>().requestUpgrade(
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
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Upgrade to ${widget.plan.name}',
      subtitle:
          'Rs ${widget.plan.price.toStringAsFixed(0)} · ${widget.plan.durationDays} days · '
          'pay via bank transfer and upload the receipt.',
      icon: Icons.workspace_premium_outlined,
      maxWidth: 920,
      primaryLabel: 'Submit request',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _submitting,
      onPrimary: (_selectedFile == null || _submitting) ? null : _submit,
      body: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: _PaymentInfo(plan: widget.plan),
            ),
            const SizedBox(width: DsSpacing.lg),
            Expanded(
              flex: 2,
              child: _UploadPanel(
                file: _selectedFile,
                onPick: _pickFile,
                onClear: () => setState(() => _selectedFile = null),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentInfo extends StatelessWidget {
  const _PaymentInfo({required this.plan});
  final PlanModel plan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.lg),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.lgR,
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
                size: 18,
              ),
              const SizedBox(width: DsSpacing.sm),
              Text(
                'Payment instructions',
                style: DsType.bodyStrong(),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          Text(
            'Transfer the amount to the account below, then upload a '
            'screenshot of the transaction on the right. Our team verifies '
            'payments and activates plans within a few hours.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.md),
          _InfoRow(label: 'Company', value: 'GOFTECH'),
          _InfoRow(label: 'Bank', value: 'Meezan Bank · Gulberg Greens'),
          _CopyableRow(label: 'Account', value: '03350112918416'),
          _CopyableRow(label: 'IBAN', value: 'PK09MEZN0003350112918416'),
          const SizedBox(height: DsSpacing.md),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.md),
          Text('SUPPORT', style: DsType.label(color: DsColors.textSecondary)),
          const SizedBox(height: DsSpacing.sm),
          _InfoRow(label: 'Phone', value: '+92 339-4683250'),
          _InfoRow(label: 'WhatsApp', value: '+92 339-4683250'),
          _InfoRow(label: 'Email', value: 'info@goftechsolutions.com'),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          Expanded(child: Text(value, style: DsType.body())),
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
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: DsType.mono(color: DsColors.textPrimary),
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 16),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$label copied.'),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _UploadPanel extends StatelessWidget {
  const _UploadPanel({
    required this.file,
    required this.onPick,
    required this.onClear,
  });
  final File? file;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.lg),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.lgR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PAYMENT SCREENSHOT',
            style: DsType.label(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.sm),
          Expanded(
            child: file == null
                ? _EmptyDrop(onPick: onPick)
                : _PreviewDrop(file: file!, onPick: onPick, onClear: onClear),
          ),
        ],
      ),
    );
  }
}

class _EmptyDrop extends StatelessWidget {
  const _EmptyDrop({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: DsRadius.lgR,
      onTap: onPick,
      child: DottedDashedBorder(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  Icons.upload_rounded,
                  color: DsColors.gold600,
                ),
              ),
              const SizedBox(height: DsSpacing.sm),
              Text('Click to upload', style: DsType.bodyStrong()),
              const SizedBox(height: 2),
              Text(
                'PNG, JPG · max 5 MB',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewDrop extends StatelessWidget {
  const _PreviewDrop({
    required this.file,
    required this.onPick,
    required this.onClear,
  });
  final File file;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: DsRadius.mdR,
            child: Image.file(file, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: DsSpacing.sm),
        Row(
          children: [
            Expanded(
              child: AppButton.secondary(
                label: 'Replace',
                icon: Icons.refresh_rounded,
                onPressed: onPick,
                fullWidth: true,
              ),
            ),
            const SizedBox(width: DsSpacing.sm),
            Expanded(
              child: AppButton.ghost(
                label: 'Remove',
                icon: Icons.delete_outline_rounded,
                onPressed: onClear,
                fullWidth: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Simple dashed-border-wrapper for the upload drop zone.
class DottedDashedBorder extends StatelessWidget {
  const DottedDashedBorder({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: DsRadius.lgR,
        color: DsColors.surface0,
        border: Border.all(
          color: DsColors.gold500.withValues(alpha: .4),
          width: 1.2,
        ),
      ),
      child: child,
    );
  }
}
