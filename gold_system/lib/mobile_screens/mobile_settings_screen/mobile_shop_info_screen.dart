import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/setting_model.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';

/// Shop identity form (name / phone / address / currency). Pushed from
/// the settings hub.
class MobileShopInfoScreen extends StatefulWidget {
  const MobileShopInfoScreen({super.key});

  @override
  State<MobileShopInfoScreen> createState() => _MobileShopInfoScreenState();
}

class _MobileShopInfoScreenState extends State<MobileShopInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _currencyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<SettingsProvider>();
      if (provider.settings == null) await provider.loadSettings();
      _hydrate(provider.settings);
    });
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _currencyCtrl.dispose();
    super.dispose();
  }

  void _hydrate(SettingsModel? s) {
    if (s == null) return;
    _shopNameCtrl.text = s.shopName ?? '';
    _phoneCtrl.text = s.shopPhone ?? '';
    _addressCtrl.text = s.shopAddress ?? '';
    _currencyCtrl.text = s.currency ?? '';
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    PermissionGuard.check(
      context: context,
      module: 'Settings',
      action: PermissionAction.update,
      onAllowed: () async {
        final messenger = ScaffoldMessenger.of(context);
        final provider = context.read<SettingsProvider>();
        final existing = provider.settings;
        final updated = (existing ??
                SettingsModel(createdOn: DateTime.now().toIso8601String()))
            .copyWith(
          shopName: _shopNameCtrl.text.trim(),
          shopPhone: _phoneCtrl.text.trim(),
          shopAddress: _addressCtrl.text.trim(),
          currency: _currencyCtrl.text.trim().isEmpty
              ? 'Rs'
              : _currencyCtrl.text.trim(),
        );
        await provider.saveSettings(updated);
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(content: Text('Shop settings saved.')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SettingsProvider>();
    return Scaffold(
      backgroundColor: DsColors.surface1,
      appBar: AppBar(
        backgroundColor: DsColors.ink900,
        foregroundColor: Colors.white,
        title: Text('Shop info', style: DsType.h3(color: Colors.white)),
        elevation: 0,
      ),
      body: RefreshIndicator(
        color: DsColors.gold500,
        onRefresh: () async {
          await provider.loadSettings();
          _hydrate(provider.settings);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            DsSpacing.md,
            DsSpacing.md,
            DsSpacing.md,
            DsSpacing.xxl,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  padding: const EdgeInsets.all(DsSpacing.md + 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Shop identity', style: DsType.h3()),
                      const SizedBox(height: 2),
                      Text(
                        'Used in the receipt header, exports and reports.',
                        style:
                            DsType.small(color: DsColors.textSecondary),
                      ),
                      const SizedBox(height: DsSpacing.lg),
                      AppFormField(
                        label: 'Shop name',
                        controller: _shopNameCtrl,
                        prefixIcon: Icons.storefront_outlined,
                        required: true,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Shop name is required'
                                : null,
                      ),
                      const SizedBox(height: DsSpacing.md),
                      AppFormField(
                        label: 'Shop phone',
                        controller: _phoneCtrl,
                        prefixIcon: Icons.call_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: DsSpacing.md),
                      AppFormField(
                        label: 'Shop address',
                        controller: _addressCtrl,
                        prefixIcon: Icons.location_on_outlined,
                        maxLines: 3,
                        minLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: DsSpacing.md),
                      AppFormField(
                        label: 'Currency symbol',
                        controller: _currencyCtrl,
                        prefixIcon: Icons.payments_outlined,
                        hint: 'Rs or PKR',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DsSpacing.lg),
                PermissionGuard(
                  module: 'Settings',
                  action: PermissionAction.update,
                  child: AppButton.primary(
                    label: 'Save settings',
                    icon: Icons.check_rounded,
                    size: AppButtonSize.lg,
                    fullWidth: true,
                    isLoading: provider.isLoading,
                    onPressed: provider.isLoading ? null : _save,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
