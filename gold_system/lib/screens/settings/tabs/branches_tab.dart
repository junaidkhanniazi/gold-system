import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/branch_model.dart';
import '../../../providers/branch_provider.dart';
import '../../../providers/user_provider.dart';

/// Owner-only branch management — list / create / edit / set-default / delete.
/// Plan limits (`hasMultiBranch`, `maxBranches`) gate the Add button.
class BranchesTab extends StatefulWidget {
  const BranchesTab({super.key});

  @override
  State<BranchesTab> createState() => _BranchesTabState();
}

class _BranchesTabState extends State<BranchesTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bp = context.read<BranchProvider>();
      bp.load();
      bp.loadPurchases();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    if (user == null || !user.isOwner) {
      return const Center(
        child: Text('Only the shop owner can manage branches.'),
      );
    }

    final bp = context.watch<BranchProvider>();
    final limits = bp.limits;

    return Padding(
      padding: const EdgeInsets.only(top: DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  limits.hasMultiBranch
                      ? 'Branches ${limits.used} of ${limits.entitled} set up '
                          '(plan allows up to ${limits.maxBranches})'
                      : 'Your plan allows 1 branch. Upgrade to add more locations.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: DsColors.ink500,
                      ),
                ),
              ),
              if (limits.hasMultiBranch) ...[
                AppButton.secondary(
                  label: 'Buy branch',
                  icon: Icons.add_business_outlined,
                  size: AppButtonSize.sm,
                  onPressed: limits.canPurchase
                      ? () => _openPurchase(context)
                      : null,
                ),
                const SizedBox(width: DsSpacing.sm),
              ],
              AppButton.primary(
                label: 'Add branch',
                icon: Icons.add,
                size: AppButtonSize.sm,
                onPressed: limits.canCreate
                    ? () => _openEditor(context)
                    : null,
              ),
            ],
          ),
          if (limits.hasMultiBranch) ...[
            const SizedBox(height: DsSpacing.sm),
            _SetupFeeNotice(limits: limits),
          ],
          const SizedBox(height: DsSpacing.md),
          if (bp.loading && bp.branches.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (bp.branches.isEmpty)
            const Expanded(
              child: Center(child: Text('No branches yet.')),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: bp.branches.length,
                separatorBuilder: (_, __) => const SizedBox(height: DsSpacing.sm),
                itemBuilder: (context, i) {
                  final b = bp.branches[i];
                  final isActive =
                      (b.serverId ?? b.id) == bp.activeBranchId;
                  return AppCard(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: DsSpacing.md,
                        vertical: DsSpacing.xs,
                      ),
                      leading: Icon(
                        Icons.storefront_outlined,
                        color: isActive ? DsColors.gold500 : DsColors.ink400,
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              b.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (b.isDefault) ...[
                            const SizedBox(width: 8),
                            _Chip(label: 'Default', tone: DsColors.gold500),
                          ],
                          if (isActive) ...[
                            const SizedBox(width: 8),
                            _Chip(label: 'Active', tone: DsColors.ink600),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        [
                          if ((b.phone ?? '').isNotEmpty) b.phone,
                          if ((b.address ?? '').isNotEmpty) b.address,
                        ].whereType<String>().join(' · '),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) => _onAction(context, action, b),
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                          if (!b.isDefault)
                            const PopupMenuItem(
                              value: 'default',
                              child: Text('Make default'),
                            ),
                          const PopupMenuItem(
                            value: 'switch',
                            child: Text('Switch to this branch'),
                          ),
                          if (!b.isDefault)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          if (bp.error != null) ...[
            const SizedBox(height: DsSpacing.sm),
            Text(
              bp.error!,
              style: const TextStyle(color: DsColors.danger),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    String action,
    Branch branch,
  ) async {
    final bp = context.read<BranchProvider>();
    final messenger = ScaffoldMessenger.of(context);

    switch (action) {
      case 'edit':
        await _openEditor(context, existing: branch);
        break;
      case 'default':
        final ok = await bp.setDefaultBranch(branch);
        messenger.showSnackBar(
          SnackBar(
            content: Text(ok ? 'Default branch updated' : (bp.error ?? 'Failed')),
          ),
        );
        break;
      case 'switch':
        await bp.switchTo(branch);
        messenger.showSnackBar(
          SnackBar(content: Text('Switched to ${branch.name}')),
        );
        break;
      case 'delete':
        final confirm = await AppDialogShell.show<bool>(
          context,
          builder: (ctx) => AppDialogShell(
            title: 'Delete branch?',
            subtitle: branch.name,
            icon: Icons.delete_outline,
            dangerPrimary: true,
            primaryLabel: 'Delete',
            onPrimary: () => Navigator.pop(ctx, true),
            onSecondary: () => Navigator.pop(ctx, false),
            body: const Text(
              'Only empty branches can be deleted. Sales, stock and customers '
              'must be cleared first.',
            ),
          ),
        );
        if (confirm != true) return;
        final ok = await bp.deleteBranch(branch);
        if (!context.mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(ok ? 'Branch deleted' : (bp.error ?? 'Failed')),
          ),
        );
        break;
    }
  }

  Future<void> _openPurchase(BuildContext context) async {
    await AppDialogShell.show<void>(
      context,
      builder: (ctx) => const _BuyBranchDialog(),
    );
  }

  Future<void> _openEditor(BuildContext context, {Branch? existing}) async {
    await AppDialogShell.show<void>(
      context,
      builder: (ctx) => _BranchEditorDialog(existing: existing),
    );
  }
}

/// Owns its [TextEditingController]s so they are never disposed while the
/// dialog route is still animating / rebuilding (fixes "used after disposed").
class _BranchEditorDialog extends StatefulWidget {
  const _BranchEditorDialog({this.existing});

  final Branch? existing;

  @override
  State<_BranchEditorDialog> createState() => _BranchEditorDialogState();
}

class _BranchEditorDialogState extends State<_BranchEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final bp = context.read<BranchProvider>();
    final existing = widget.existing;
    final ok = existing == null
        ? await bp.createBranch(
            name: _nameCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            address: _addressCtrl.text.trim(),
          )
        : await bp.updateBranch(
            existing.copyWith(
              name: _nameCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              address: _addressCtrl.text.trim(),
            ),
          );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(bp.error ?? 'Failed')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppDialogShell(
      title: existing == null ? 'Add branch' : 'Edit branch',
      subtitle: existing == null
          ? 'Each branch keeps its own stock, sales and customers.'
          : existing.name,
      icon: Icons.storefront_outlined,
      primaryLabel: existing == null ? 'Create' : 'Save',
      primaryLoading: _saving,
      onPrimary: _saving ? null : _submit,
      onSecondary: _saving ? null : () => Navigator.pop(context),
      body: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Branch name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            TextFormField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(labelText: 'Phone'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: DsSpacing.md),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(labelText: 'Address'),
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.tone});
  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: DsRadius.smR,
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: tone, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// States the one-time charge and surfaces anything still awaiting approval, so
/// the owner knows why "Add branch" is disabled.
class _SetupFeeNotice extends StatelessWidget {
  const _SetupFeeNotice({required this.limits});

  final BranchLimits limits;

  @override
  Widget build(BuildContext context) {
    final fee = limits.setupFee.toStringAsFixed(0);
    final pending = limits.pendingPurchases;

    final String message;
    final IconData icon;
    final Color tone;
    if (pending > 0) {
      icon = Icons.hourglass_bottom;
      tone = DsColors.gold500;
      message = pending == 1
          ? '1 branch payment is under review. The slot unlocks once we confirm it.'
          : '$pending branch payments are under review. Slots unlock once we confirm them.';
    } else if (limits.used < limits.entitled) {
      icon = Icons.check_circle_outline;
      tone = DsColors.success;
      message =
          'You have ${limits.entitled - limits.used} paid slot(s) ready. Add the branch now.';
    } else {
      icon = Icons.info_outline;
      tone = DsColors.ink500;
      message =
          'Every extra branch has a one-time setup fee of Rs $fee. Buy a slot, '
          'then add the branch once the payment is confirmed.';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.md,
        vertical: DsSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: DsRadius.smR,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, color: DsColors.ink600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Buy one branch slot: name the branch, attach the payment screenshot, submit.
/// Approval happens in the admin panel, so this never creates a branch itself.
class _BuyBranchDialog extends StatefulWidget {
  const _BuyBranchDialog();

  @override
  State<_BuyBranchDialog> createState() => _BuyBranchDialogState();
}

class _BuyBranchDialogState extends State<_BuyBranchDialog> {
  final _nameCtrl = TextEditingController();
  File? _proof;
  bool _saving = false;
  String? _fileError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickProof() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    final picked = result?.files.single;
    if (picked == null || picked.path == null) return;
    if (picked.size > 5 * 1024 * 1024) {
      setState(() => _fileError = 'Screenshot must be smaller than 5MB');
      return;
    }
    setState(() {
      _proof = File(picked.path!);
      _fileError = null;
    });
  }

  Future<void> _submit() async {
    if (_proof == null) {
      setState(() => _fileError = 'Attach the payment screenshot');
      return;
    }
    setState(() => _saving = true);
    final bp = context.read<BranchProvider>();
    final ok = await bp.purchaseBranchSlot(
      paymentProof: _proof!,
      branchName: _nameCtrl.text.trim(),
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Payment submitted. The slot unlocks once we confirm it.'),
        ),
      );
      return;
    }
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(bp.error ?? 'Failed')));
  }

  @override
  Widget build(BuildContext context) {
    final limits = context.watch<BranchProvider>().limits;
    final fee = limits.setupFee.toStringAsFixed(0);

    return AppDialogShell(
      title: 'Buy a branch',
      subtitle: 'One-time setup fee of Rs $fee',
      icon: Icons.add_business_outlined,
      primaryLabel: 'Submit payment',
      primaryLoading: _saving,
      onPrimary: _saving ? null : _submit,
      onSecondary: _saving ? null : () => Navigator.pop(context),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Transfer Rs $fee, then attach the receipt. We confirm it and the '
            'branch slot opens on your account.',
            style: TextStyle(fontSize: 12, color: DsColors.ink500),
          ),
          const SizedBox(height: DsSpacing.md),
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Branch name (optional)',
              helperText: 'Helps us match the payment to the right shop.',
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickProof,
            icon: const Icon(Icons.attach_file),
            label: Text(
              _proof == null
                  ? 'Attach payment screenshot'
                  : _proof!.path.split(Platform.pathSeparator).last,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_fileError != null) ...[
            const SizedBox(height: DsSpacing.xs),
            Text(
              _fileError!,
              style: const TextStyle(fontSize: 12, color: DsColors.danger),
            ),
          ],
        ],
      ),
    );
  }
}
