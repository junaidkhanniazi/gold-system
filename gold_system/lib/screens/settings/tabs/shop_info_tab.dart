import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/setting_model.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/permission_guard.dart';

/// Shop information form — name, phone, address, currency.
/// Lives inside the [ShopSettingsScreen] tab structure.
class ShopInfoTab extends StatefulWidget {
  const ShopInfoTab({super.key});

  @override
  State<ShopInfoTab> createState() => _ShopInfoTabState();
}

class _ShopInfoTabState extends State<ShopInfoTab> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  String? _currency;

  bool _populated = false;

  static const _currencies = [
    ('PKR', 'Pakistani Rupee'),
    ('INR', 'Indian Rupee'),
    ('USD', 'US Dollar'),
    ('SAR', 'Saudi Riyal'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<SettingsProvider>();
      await provider.init();
      await provider.loadSettings();
      _populateFromProvider();
    });
  }

  void _populateFromProvider() {
    final settings = context.read<SettingsProvider>().settings;
    if (settings == null || _populated) return;
    _shopNameController.text = settings.shopName ?? '';
    _phoneController.text = settings.shopPhone ?? '';
    _addressController.text = settings.shopAddress ?? '';
    setState(() {
      _currency = settings.currency;
      _populated = true;
    });
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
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
        await provider.saveSettings(
          SettingsModel(
            shopName: _shopNameController.text.trim(),
            shopPhone: _phoneController.text.trim(),
            shopAddress: _addressController.text.trim(),
            currency: _currency ?? 'PKR',
            createdOn: DateTime.now().toIso8601String(),
          ),
        );
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(content: Text('Shop settings saved')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Try to populate once the provider's hydrated.
    _populateFromProvider();
    final provider = context.watch<SettingsProvider>();
    final isSynced = provider.settings?.isSynced == 1;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: AppCard(
            padding: const EdgeInsets.all(DsSpacing.xxl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Shop information', style: DsType.h2()),
                            const SizedBox(height: 2),
                            Text(
                              'Used on receipts, exports, and the in-app header.',
                              style: DsType.body(color: DsColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      AppChip(
                        label: isSynced ? 'Synced' : 'Pending sync',
                        tone: isSynced
                            ? AppChipTone.success
                            : AppChipTone.warning,
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.xxl),
                  _FieldLabel('Shop name'),
                  TextFormField(
                    controller: _shopNameController,
                    style: DsType.body(),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Assan Jewel',
                      prefixIcon: Icon(Icons.storefront_outlined, size: 18),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: DsSpacing.lg),
                  _FieldLabel('Phone'),
                  TextFormField(
                    controller: _phoneController,
                    style: DsType.body(),
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      hintText: '+92 …',
                      prefixIcon: Icon(Icons.call_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: DsSpacing.lg),
                  _FieldLabel('Address'),
                  TextFormField(
                    controller: _addressController,
                    style: DsType.body(),
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Street, area, city',
                      prefixIcon: Icon(Icons.place_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: DsSpacing.lg),
                  _FieldLabel('Currency'),
                  DropdownButtonFormField<String>(
                    initialValue: _currency,
                    style: DsType.body(),
                    decoration: const InputDecoration(
                      hintText: 'Select currency',
                      prefixIcon: Icon(Icons.attach_money_rounded, size: 18),
                    ),
                    items: [
                      for (final c in _currencies)
                        DropdownMenuItem(
                          value: c.$1,
                          child: Text('${c.$1} · ${c.$2}'),
                        ),
                    ],
                    onChanged: (value) => setState(() => _currency = value),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: DsSpacing.xxl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PermissionGuard(
                        module: 'Settings',
                        action: PermissionAction.update,
                        child: AppButton.secondary(
                          label: 'Sync now',
                          icon: Icons.cloud_sync_outlined,
                          size: AppButtonSize.md,
                          isLoading: provider.isLoading,
                          onPressed: provider.isLoading
                              ? null
                              : () => provider.syncUnsyncedSettings(),
                        ),
                      ),
                      const SizedBox(width: DsSpacing.sm),
                      PermissionGuard(
                        module: 'Settings',
                        action: PermissionAction.update,
                        child: AppButton.primary(
                          label: 'Save changes',
                          icon: Icons.check_rounded,
                          size: AppButtonSize.md,
                          isLoading: provider.isLoading,
                          onPressed: provider.isLoading ? null : _save,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.textSecondary),
      ),
    );
  }
}
