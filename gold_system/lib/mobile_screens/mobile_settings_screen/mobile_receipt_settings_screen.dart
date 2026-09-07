import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/setting_model.dart';
import '../../providers/settings_provider.dart';
import '../../services/receipt_pdf_service.dart';
import '../../screens/widgets/permission_guard.dart';

/// Mobile equivalent of desktop `ReceiptTab`. Logo upload + header/footer
/// + tax line + live preview tile. Saves via the same SettingsProvider
/// so receipts/print share the same `shopLogoPath` & `taxRate`.
class MobileReceiptSettingsScreen extends StatefulWidget {
  const MobileReceiptSettingsScreen({super.key});

  @override
  State<MobileReceiptSettingsScreen> createState() =>
      _MobileReceiptSettingsScreenState();
}

class _MobileReceiptSettingsScreenState
    extends State<MobileReceiptSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _headerCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();
  final _taxRateCtrl = TextEditingController();
  final _taxLabelCtrl = TextEditingController();

  bool _showLogo = true;
  String? _logoPath;
  bool _logoCleared = false;
  bool _populated = false;
  bool _pickingLogo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<SettingsProvider>();
      if (provider.settings == null) await provider.loadSettings();
      _populate();
    });
  }

  void _populate() {
    final s = context.read<SettingsProvider>().settings;
    if (s == null || _populated) return;
    _headerCtrl.text = s.receiptHeader ?? '';
    _footerCtrl.text = s.receiptFooter ?? '';
    _termsCtrl.text = s.receiptTerms ?? '';
    _taxRateCtrl.text =
        s.taxRate == null ? '' : s.taxRate!.toStringAsFixed(2);
    _taxLabelCtrl.text = s.taxLabel ?? '';
    setState(() {
      _showLogo = s.showShopLogo;
      _logoPath = s.shopLogoPath;
      _populated = true;
    });
  }

  @override
  void dispose() {
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    _termsCtrl.dispose();
    _taxRateCtrl.dispose();
    _taxLabelCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    setState(() => _pickingLogo = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        withData: false,
      );
      if (result == null || result.files.single.path == null) return;
      final picked = File(result.files.single.path!);
      final size = await picked.length();
      if (size > 2 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logo must be smaller than 2 MB.')),
        );
        return;
      }
      final docs = await getApplicationDocumentsDirectory();
      final logoDir = Directory(p.join(docs.path, 'shop_logo'));
      if (!await logoDir.exists()) await logoDir.create(recursive: true);
      final ext = p.extension(picked.path).toLowerCase();
      final dest = File(p.join(
        logoDir.path,
        'logo_${DateTime.now().millisecondsSinceEpoch}$ext',
      ));
      await picked.copy(dest.path);
      if (!mounted) return;
      setState(() {
        _logoPath = dest.path;
        _logoCleared = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load image: $e')),
      );
    } finally {
      if (mounted) setState(() => _pickingLogo = false);
    }
  }

  void _removeLogo() {
    setState(() {
      _logoPath = null;
      _logoCleared = true;
    });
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
          receiptHeader: _headerCtrl.text.trim().isEmpty
              ? null
              : _headerCtrl.text.trim(),
          receiptFooter: _footerCtrl.text.trim().isEmpty
              ? null
              : _footerCtrl.text.trim(),
          receiptTerms: _termsCtrl.text.trim().isEmpty
              ? null
              : _termsCtrl.text.trim(),
          taxRate: _taxRateCtrl.text.trim().isEmpty
              ? null
              : double.tryParse(_taxRateCtrl.text.trim()),
          taxLabel: _taxLabelCtrl.text.trim().isEmpty
              ? 'Tax'
              : _taxLabelCtrl.text.trim(),
          showShopLogo: _showLogo,
          shopLogoPath: _logoCleared ? null : _logoPath,
          clearShopLogoPath: _logoCleared,
        );
        final ok = await provider.saveSettings(updated);
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Receipt settings saved.'
                  : provider.errorMessage ??
                      'Could not save the receipt settings.',
            ),
          ),
        );
      },
    );
  }

  /// Paper size the receipts are rendered and printed at. Device-local:
  /// the phone's paired printer is not necessarily the shop counter's.
  Widget _paperSizeCard(SettingsProvider provider) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paper size', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Applied to every receipt printed or shared from this device.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          Wrap(
            spacing: DsSpacing.sm,
            runSpacing: DsSpacing.sm,
            children: [
              for (final f in ReceiptPdfService.formats)
                ChoiceChip(
                  label: Text(ReceiptPdfService.formatLabels[f] ?? f),
                  selected: provider.receiptFormat == f,
                  onSelected: (_) => provider.setReceiptFormat(f),
                  selectedColor: DsColors.gold50,
                  labelStyle: provider.receiptFormat == f
                      ? DsType.bodyStrong(color: DsColors.gold800)
                      : DsType.body(color: DsColors.textSecondary),
                  side: BorderSide(
                    color: provider.receiptFormat == f
                        ? DsColors.gold500
                        : DsColors.border,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _populate();
    final provider = context.watch<SettingsProvider>();
    return Scaffold(
      backgroundColor: DsColors.surface1,
      appBar: AppBar(
        backgroundColor: DsColors.ink900,
        foregroundColor: Colors.white,
        title:
            Text('Receipt customization', style: DsType.h3(color: Colors.white)),
        elevation: 0,
      ),
      body: SingleChildScrollView(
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
              _logoCard(),
              const SizedBox(height: DsSpacing.md),
              _textCard(),
              const SizedBox(height: DsSpacing.md),
              _taxCard(),
              const SizedBox(height: DsSpacing.md),
              _previewCard(provider),
              const SizedBox(height: DsSpacing.md),
              _paperSizeCard(provider),
              const SizedBox(height: DsSpacing.lg),
              PermissionGuard(
                module: 'Settings',
                action: PermissionAction.update,
                child: AppButton.primary(
                  label: 'Save receipt settings',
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
    );
  }

  Widget _logoCard() {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Shop logo', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Shown at the top of each receipt and PDF.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          Container(
            height: 120,
            decoration: BoxDecoration(
              color: DsColors.surface1,
              borderRadius: DsRadius.mdR,
              border: Border.all(color: DsColors.border),
            ),
            alignment: Alignment.center,
            child: _logoPath != null && File(_logoPath!).existsSync()
                ? ClipRRect(
                    borderRadius: DsRadius.smR,
                    child: Image.file(
                      File(_logoPath!),
                      height: 100,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        size: 48,
                        color: DsColors.textSecondary,
                      ),
                    ),
                  )
                : Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [DsColors.gold300, DsColors.gold700],
                      ),
                      borderRadius: DsRadius.mdR,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'A',
                      style: DsType.wordmark(
                        size: 36,
                        color: DsColors.ink900,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: DsSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton.ghost(
                  label: _logoPath == null ? 'Upload logo' : 'Replace',
                  icon: Icons.upload_file_outlined,
                  isLoading: _pickingLogo,
                  onPressed: _pickingLogo ? null : _pickLogo,
                  fullWidth: true,
                ),
              ),
              if (_logoPath != null) ...[
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: AppButton.danger(
                    label: 'Remove',
                    icon: Icons.delete_outline_rounded,
                    onPressed: _removeLogo,
                    fullWidth: true,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _showLogo,
            activeColor: DsColors.gold500,
            onChanged: (v) => setState(() => _showLogo = v),
            title: Text('Show logo on receipts', style: DsType.bodyStrong()),
            subtitle: Text(
              _showLogo
                  ? 'Logo is rendered above the shop name.'
                  : 'Receipts will show only the shop name.',
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _textCard() {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Header & footer', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Custom lines printed on every receipt.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          AppFormField(
            label: 'Header line',
            controller: _headerCtrl,
            prefixIcon: Icons.subtitles_outlined,
            hint: 'e.g. Trusted jewelers since 1995',
            maxLength: 80,
          ),
          const SizedBox(height: DsSpacing.md),
          AppFormField(
            label: 'Footer message',
            controller: _footerCtrl,
            prefixIcon: Icons.favorite_outline_rounded,
            hint: 'e.g. Thank you for your visit!',
            maxLength: 120,
          ),
          const SizedBox(height: DsSpacing.md),
          AppFormField(
            label: 'Terms / policy',
            controller: _termsCtrl,
            hint:
                'Exchanges within 7 days · Custom orders non-refundable',
            maxLines: 3,
            minLines: 2,
            maxLength: 400,
          ),
        ],
      ),
    );
  }

  Widget _taxCard() {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tax', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Optional tax line. Leave rate empty to omit.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          AppFormField(
            label: 'Tax rate (%)',
            controller: _taxRateCtrl,
            prefixIcon: Icons.percent_rounded,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(r'^\d{0,2}(\.\d{0,2})?$'),
              ),
            ],
            hint: '0',
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final parsed = double.tryParse(v.trim());
              if (parsed == null) return 'Enter a number';
              if (parsed < 0 || parsed > 100) return 'Between 0 and 100';
              return null;
            },
          ),
          const SizedBox(height: DsSpacing.md),
          AppFormField(
            label: 'Tax label',
            controller: _taxLabelCtrl,
            prefixIcon: Icons.label_outline_rounded,
            hint: 'Tax · GST · VAT',
          ),
        ],
      ),
    );
  }

  Widget _previewCard(SettingsProvider provider) {
    final s = provider.settings;
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Live preview', style: DsType.h3()),
          const SizedBox(height: 2),
          Text(
            'Approximate of what receipts will look like.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const SizedBox(height: DsSpacing.md),
          Container(
            padding: const EdgeInsets.all(DsSpacing.md),
            decoration: BoxDecoration(
              color: DsColors.surface0,
              borderRadius: DsRadius.mdR,
              border: Border.all(color: DsColors.border),
            ),
            child: Column(
              children: [
                if (_showLogo && _logoPath != null &&
                    File(_logoPath!).existsSync())
                  Padding(
                    padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                    child: Image.file(
                      File(_logoPath!),
                      height: 48,
                      fit: BoxFit.contain,
                    ),
                  )
                else if (_showLogo)
                  Container(
                    width: 36,
                    height: 36,
                    margin: const EdgeInsets.only(bottom: DsSpacing.sm),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [DsColors.gold300, DsColors.gold700],
                      ),
                      borderRadius: DsRadius.smR,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'A',
                      style: DsType.wordmark(
                        size: 22,
                        color: DsColors.ink900,
                      ),
                    ),
                  ),
                Text(
                  s?.shopName ?? 'Your shop name',
                  style: DsType.h3(),
                  textAlign: TextAlign.center,
                ),
                if (_headerCtrl.text.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _headerCtrl.text.trim(),
                      style:
                          DsType.small(color: DsColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: DsSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DsSpacing.sm,
                    vertical: DsSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: DsColors.gold500.withValues(alpha: .12),
                    borderRadius: DsRadius.smR,
                  ),
                  child: Text(
                    'INVOICE',
                    style: DsType.smallStrong(color: DsColors.gold700)
                        .copyWith(letterSpacing: 1.4),
                  ),
                ),
                const SizedBox(height: DsSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Subtotal', style: DsType.small()),
                    Text('Rs 12,500', style: DsType.bodyStrong()),
                  ],
                ),
                if (_taxRateCtrl.text.trim().isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _taxLabelCtrl.text.trim().isEmpty
                            ? 'Tax'
                            : _taxLabelCtrl.text.trim(),
                        style: DsType.small(),
                      ),
                      Text(
                        '${_taxRateCtrl.text.trim()}%',
                        style: DsType.bodyStrong(),
                      ),
                    ],
                  ),
                if (_footerCtrl.text.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: DsSpacing.md),
                    child: Text(
                      _footerCtrl.text.trim(),
                      style:
                          DsType.small(color: DsColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
