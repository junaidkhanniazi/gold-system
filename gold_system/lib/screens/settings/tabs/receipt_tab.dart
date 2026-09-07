import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/setting_model.dart';
import '../../../models/receipt_data.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/receipt_pdf_service.dart';
import '../../widgets/permission_guard.dart';
import '../../widgets/receipt_preview_dialog.dart';

/// Receipt customization tab — header/footer notes, tax line, logo toggle,
/// plus a live preview that updates as you type.
class ReceiptTab extends StatefulWidget {
  const ReceiptTab({super.key});

  @override
  State<ReceiptTab> createState() => _ReceiptTabState();
}

class _ReceiptTabState extends State<ReceiptTab> {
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
      await provider.init();
      await provider.loadSettings();
    });
  }

  void _populateFromProvider() {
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
      // Copy into the app documents dir so a moved/renamed source file
      // doesn't break future receipts.
      final docs = await getApplicationDocumentsDirectory();
      final logoDir = Directory(p.join(docs.path, 'shop_logo'));
      if (!await logoDir.exists()) {
        await logoDir.create(recursive: true);
      }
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

  @override
  void dispose() {
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    _termsCtrl.dispose();
    _taxRateCtrl.dispose();
    _taxLabelCtrl.dispose();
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
        final existing = provider.settings;
        final updated = (existing ?? SettingsModel(createdOn: DateTime.now().toIso8601String()))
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
                  ? 'Receipt settings saved'
                  : provider.errorMessage ??
                      'Could not save the receipt settings.',
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _populateFromProvider();
    final provider = context.watch<SettingsProvider>();

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 980;
            final form = _buildForm(provider);
            final preview = _buildPreview(provider);
            if (isWide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: form),
                    const SizedBox(width: DsSpacing.lg),
                    Expanded(flex: 2, child: preview),
                  ],
                ),
              );
            }
            return Column(
              children: [
                form,
                const SizedBox(height: DsSpacing.lg),
                preview,
              ],
            );
          },
        ),
      ],
    );
  }

  // ── FORM ───────────────────────────────────────────────────────────
  Widget _buildForm(SettingsProvider provider) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Receipt customization', style: DsType.h2()),
                      const SizedBox(height: 2),
                      Text(
                        'Header note, footer, tax line, and logo. Applies '
                        'to every printed and shared receipt.',
                        style:
                            DsType.body(color: DsColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.xxl),

            _Label('Header line (under shop name)'),
            TextFormField(
              controller: _headerCtrl,
              style: DsType.body(),
              maxLength: 80,
              decoration: const InputDecoration(
                hintText: 'e.g. Trusted jewelers since 1995',
                prefixIcon:
                    Icon(Icons.subtitles_outlined, size: 18),
                counterText: '',
              ),
            ),
            const SizedBox(height: DsSpacing.lg),

            _Label('Footer message'),
            TextFormField(
              controller: _footerCtrl,
              style: DsType.body(),
              maxLength: 120,
              decoration: const InputDecoration(
                hintText: 'e.g. Thank you for your visit!',
                prefixIcon: Icon(Icons.favorite_outline_rounded, size: 18),
                counterText: '',
              ),
            ),
            const SizedBox(height: DsSpacing.lg),

            _Label('Terms / policy (shown at the bottom)'),
            TextFormField(
              controller: _termsCtrl,
              style: DsType.body(),
              maxLines: 3,
              minLines: 2,
              maxLength: 400,
              decoration: const InputDecoration(
                hintText:
                    'Exchanges within 7 days · Custom orders non-refundable',
                counterText: '',
              ),
            ),
            const SizedBox(height: DsSpacing.lg),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Label('Tax rate (%)'),
                      TextFormField(
                        controller: _taxRateCtrl,
                        style: DsType.body(),
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d{0,2}(\.\d{0,2})?$'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          hintText: '0',
                          prefixIcon: Icon(Icons.percent_rounded, size: 18),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final parsed = double.tryParse(v.trim());
                          if (parsed == null) return 'Enter a number';
                          if (parsed < 0 || parsed > 100) {
                            return 'Between 0 and 100';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Label('Tax label'),
                      TextFormField(
                        controller: _taxLabelCtrl,
                        style: DsType.body(),
                        decoration: const InputDecoration(
                          hintText: 'GST, VAT, Sales tax…',
                          prefixIcon: Icon(Icons.label_outline_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),

            _Label('Shop logo'),
            Container(
              padding: const EdgeInsets.all(DsSpacing.md),
              decoration: BoxDecoration(
                color: DsColors.surface1,
                borderRadius: DsRadius.mdR,
                border: Border.all(color: DsColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LogoTile(path: _logoPath),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _logoPath == null
                              ? 'No logo uploaded'
                              : 'Custom logo ready',
                          style: DsType.bodyStrong(),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _logoPath == null
                              ? "Falls back to the gold 'A' wordmark on receipts."
                              : 'This image will appear above your shop '
                                  'name on every receipt.',
                          style:
                              DsType.small(color: DsColors.textSecondary),
                        ),
                        const SizedBox(height: DsSpacing.sm),
                        Wrap(
                          spacing: DsSpacing.sm,
                          children: [
                            AppButton.secondary(
                              label: _logoPath == null
                                  ? 'Upload logo'
                                  : 'Replace',
                              icon: Icons.image_outlined,
                              size: AppButtonSize.sm,
                              isLoading: _pickingLogo,
                              onPressed: _pickingLogo ? null : _pickLogo,
                            ),
                            if (_logoPath != null)
                              AppButton.ghost(
                                label: 'Remove',
                                icon: Icons.delete_outline_rounded,
                                size: AppButtonSize.sm,
                                onPressed: _removeLogo,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DsSpacing.md),
            SwitchListTile.adaptive(
              value: _showLogo,
              onChanged: (v) => setState(() => _showLogo = v),
              title: Text('Show logo on receipt', style: DsType.bodyStrong()),
              subtitle: Text(
                _logoPath == null
                    ? "Toggles the gold 'A' wordmark above your shop name."
                    : 'Toggles your uploaded logo above your shop name.',
                style: DsType.small(color: DsColors.textSecondary),
              ),
              contentPadding: EdgeInsets.zero,
              activeThumbColor: DsColors.gold500,
            ),
            const SizedBox(height: DsSpacing.lg),

            _Label('Paper size'),
            Text(
              'Every receipt — printed, saved or shared — is rendered at '
              'this size. Stored on this computer, so a counter with a '
              'thermal roll and an office with an A4 printer can differ.',
              style: DsType.small(color: DsColors.textSecondary),
            ),
            const SizedBox(height: DsSpacing.sm),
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
            const SizedBox(height: DsSpacing.lg),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton.secondary(
                  label: 'Preview receipt',
                  icon: Icons.visibility_outlined,
                  size: AppButtonSize.md,
                  tooltip: 'Render a sample receipt exactly as it will print',
                  onPressed: () => _openPreview(provider),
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
    );
  }

  /// Renders a sample receipt through the real PDF pipeline using the
  /// values currently typed into the form — including unsaved edits — so
  /// what the operator sees is exactly what the printer will produce.
  void _openPreview(SettingsProvider provider) {
    final shop = provider.settings;
    final taxRate = double.tryParse(_taxRateCtrl.text.trim());
    const subTotal = 633000.0;
    const discount = 8000.0;
    final taxAmount =
        taxRate == null ? 0.0 : (subTotal - discount) * taxRate / 100;
    final grandTotal = subTotal - discount + taxAmount;

    final sample = ReceiptData(
      shopName: shop?.shopName ?? 'Your shop name',
      shopPhone: shop?.shopPhone,
      shopAddress: shop?.shopAddress,
      currency: shop?.currency ?? 'Rs',
      invoiceNumber: 'SAMPLE-001',
      date: DateFormat('dd MMM yyyy · HH:mm').format(DateTime.now()),
      customerName: 'Sample customer',
      customerPhone: '0300 0000000',
      receiptTitle: 'INVOICE',
      paymentStatus: 'partial',
      items: const [
        ReceiptLineItem(
          name: 'Gold chain',
          detail: '8.5g × 1',
          price: 488000,
          purity: '22k',
          netWeight: 8.2,
          wastageGrams: 0.3,
          totalWeight: 8.5,
          ratePerGram: 52000,
          goldValue: 442000,
          makingCharge: 41000,
          stonePrice: 5000,
        ),
        ReceiptLineItem(
          name: 'Diamond ring',
          detail: '2.4g × 2',
          price: 145000,
          purity: '18k',
          netWeight: 2.4,
          wastageGrams: 0,
          totalWeight: 2.4,
          ratePerGram: 42500,
          goldValue: 102000,
          makingCharge: 18000,
          stonePrice: 25000,
          quantity: 2,
        ),
      ],
      subTotal: subTotal,
      discount: discount,
      grandTotal: grandTotal,
      paidAmount: 400000,
      remaining: grandTotal - 400000,
      headerNote: _headerCtrl.text.trim().isEmpty
          ? null
          : _headerCtrl.text.trim(),
      footerMessage:
          _footerCtrl.text.trim().isEmpty ? null : _footerCtrl.text.trim(),
      terms: _termsCtrl.text.trim().isEmpty ? null : _termsCtrl.text.trim(),
      taxRate: taxRate,
      taxLabel:
          _taxLabelCtrl.text.trim().isEmpty ? 'Tax' : _taxLabelCtrl.text.trim(),
      taxAmount: taxAmount,
      showShopLogo: _showLogo,
      shopLogoPath: _logoCleared ? null : _logoPath,
      goldRate24k: 56000,
      goldRateUsed: 52000,
      goldRatePurity: '22k',
    );

    ReceiptPreviewDialog.show(
      context,
      sample,
      title: 'Sample receipt',
    );
  }

  // ── PREVIEW ────────────────────────────────────────────────────────
  Widget _buildPreview(SettingsProvider provider) {
    final shop = provider.settings;
    final headerNote = _headerCtrl.text.trim().isEmpty
        ? null
        : _headerCtrl.text.trim();
    final footer = _footerCtrl.text.trim().isEmpty
        ? null
        : _footerCtrl.text.trim();
    final terms = _termsCtrl.text.trim().isEmpty
        ? null
        : _termsCtrl.text.trim();
    final taxRate = double.tryParse(_taxRateCtrl.text.trim());
    final taxLabel =
        _taxLabelCtrl.text.trim().isEmpty ? 'Tax' : _taxLabelCtrl.text.trim();

    return AppCard(
      variant: AppCardVariant.muted,
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.visibility_outlined,
                size: 14,
                color: DsColors.textSecondary,
              ),
              const SizedBox(width: DsSpacing.sm),
              Text(
                'LIVE PREVIEW',
                style: DsType.label(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          // The receipt-card mockup itself.
          Container(
            padding: const EdgeInsets.all(DsSpacing.lg),
            decoration: BoxDecoration(
              color: DsColors.surface0,
              borderRadius: DsRadius.lgR,
              border: Border.all(color: DsColors.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_showLogo) ...[
                  Center(child: _LogoTile(path: _logoPath, size: 44)),
                  const SizedBox(height: DsSpacing.sm),
                ],
                Center(
                  child: Text(
                    shop?.shopName ?? 'Your shop name',
                    style: DsType.h2(),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (headerNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      headerNote,
                      textAlign: TextAlign.center,
                      style:
                          DsType.small(color: DsColors.textSecondary),
                    ),
                  ),
                if ((shop?.shopAddress ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      shop!.shopAddress!,
                      textAlign: TextAlign.center,
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ),
                const SizedBox(height: DsSpacing.md),
                const Divider(height: 1, color: DsColors.divider),
                const SizedBox(height: DsSpacing.md),

                // Sample items
                _PreviewRow(label: '2 × Diamond ring', value: 'Rs 145,000'),
                const SizedBox(height: 4),
                _PreviewRow(label: '1 × Gold chain 8g', value: 'Rs 488,000'),

                const SizedBox(height: DsSpacing.md),
                const Divider(height: 1, color: DsColors.divider),
                const SizedBox(height: DsSpacing.md),

                _PreviewRow(
                  label: 'Subtotal',
                  value: 'Rs 633,000',
                  muted: true,
                ),
                const SizedBox(height: 4),
                _PreviewRow(
                  label: 'Discount',
                  value: '- Rs 5,000',
                  muted: true,
                ),
                if (taxRate != null) ...[
                  const SizedBox(height: 4),
                  _PreviewRow(
                    label: '$taxLabel (${taxRate.toStringAsFixed(2)}%)',
                    value: 'Rs ${_taxPreviewAmount(taxRate)}',
                    muted: true,
                  ),
                ],
                const SizedBox(height: DsSpacing.sm),
                _PreviewRow(
                  label: 'Total',
                  value: 'Rs ${_totalPreviewAmount(taxRate)}',
                  bold: true,
                ),
                const SizedBox(height: DsSpacing.md),
                Center(
                  child: Text(
                    'INVOICE 2026-04829 · ${_today()}',
                    style: DsType.small(color: DsColors.textSecondary)
                        .copyWith(fontSize: 10, letterSpacing: 1.2),
                  ),
                ),
                if (footer != null) ...[
                  const SizedBox(height: DsSpacing.md),
                  Center(
                    child: Text(
                      footer,
                      style: DsType.bodyStrong(color: DsColors.gold700),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                if (terms != null) ...[
                  const SizedBox(height: DsSpacing.md),
                  Text(
                    terms,
                    style: DsType.small(color: DsColors.textSecondary)
                        .copyWith(fontSize: 10, height: 1.45),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.sm),
          Text(
            'This preview mirrors the printed receipt. Save changes to apply them.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
        ],
      ),
    );
  }

  String _taxPreviewAmount(double rate) {
    // Subtotal 633000 - discount 5000 = 628000 base
    final amount = 628000 * (rate / 100);
    return NumberFormat.decimalPattern().format(amount.round());
  }

  String _totalPreviewAmount(double? rate) {
    final base = 633000 - 5000.0;
    final withTax = base + (base * ((rate ?? 0) / 100));
    return NumberFormat.decimalPattern().format(withTax.round());
  }

  String _today() => DateFormat('d MMM yyyy').format(DateTime.now());
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.xs + 2),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.textSecondary),
      ),
    );
  }
}

/// Square tile that shows the uploaded shop logo, or the gold "A"
/// wordmark fallback. Used in both the form's "Shop logo" card and the
/// live preview header.
class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.path, this.size = 56});
  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (path != null && File(path!).existsSync()) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: DsRadius.smR,
          border: Border.all(color: DsColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.file(
          File(path!),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _wordmark(),
        ),
      );
    }
    return _wordmark();
  }

  Widget _wordmark() => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [DsColors.gold300, DsColors.gold700],
          ),
          borderRadius: DsRadius.smR,
        ),
        alignment: Alignment.center,
        child: Text(
          'A',
          style: DsType.wordmark(size: size * 0.55, color: DsColors.ink900),
        ),
      );
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.label,
    required this.value,
    this.muted = false,
    this.bold = false,
  });
  final String label;
  final String value;
  final bool muted;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final color = muted ? DsColors.textSecondary : DsColors.ink900;
    final labelStyle = bold ? DsType.bodyStrong() : DsType.small(color: color);
    final valueStyle = bold
        ? DsType.bodyStrong()
        : DsType.mono().copyWith(color: color);
    return Row(
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        Text(value, style: valueStyle),
      ],
    );
  }
}
