import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/receipt_data.dart';
import '../../providers/settings_provider.dart';
import '../../services/receipt_pdf_service.dart';

/// Mobile equivalent of `PostSaleReceiptDialog`. Shown immediately after a
/// sale completes. Pass [data] assembled via `ReceiptBuilder.fromSale` so
/// header / footer / tax / logo from Receipt Settings flow through.
class MobilePostSaleReceiptSheet extends StatefulWidget {
  const MobilePostSaleReceiptSheet({super.key, required this.data});

  final ReceiptData data;

  static Future<void> show(BuildContext context, ReceiptData data) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      barrierColor: DsColors.scrim,
      useSafeArea: true,
      builder: (_) => MobilePostSaleReceiptSheet(data: data),
    );
  }

  @override
  State<MobilePostSaleReceiptSheet> createState() =>
      _MobilePostSaleReceiptSheetState();
}

class _MobilePostSaleReceiptSheetState
    extends State<MobilePostSaleReceiptSheet> {
  bool _printing = false;
  bool _saving = false;
  bool _sharing = false;

  ReceiptData get data => widget.data;

  /// The shop's chosen paper size, so a counter with a thermal roll gets
  /// an 80 mm receipt rather than an A4 sheet scaled onto the roll.
  String get _format => context.read<SettingsProvider>().receiptFormat;

  Future<Uint8List> _bytes() => ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: _format,
      );

  Future<void> _print() async {
    setState(() => _printing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final format = _format;
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: format,
      );
      await ReceiptPdfService.printReceiptPdf(bytes, printerType: format);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Print failed: $e')));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _bytes();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Receipt_${data.invoiceNumber ?? "sale"}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _whatsapp() async {
    final phone = (data.customerPhone ?? '').trim();
    final messenger = ScaffoldMessenger.of(context);
    if (phone.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No customer phone — receipt can only be saved.'),
        ),
      );
      return;
    }
    setState(() => _sharing = true);
    try {
      final bytes = await _bytes();
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/Receipt_${data.invoiceNumber ?? "sale"}.pdf';
      await File(path).writeAsBytes(bytes);
      await _openWhatsApp(phone, path);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('WhatsApp failed: $e')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _openWhatsApp(String phone, String filePath) async {
    String clean = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!clean.startsWith('+')) {
      clean = '+92${clean.startsWith('0') ? clean.substring(1) : clean}';
    }
    final shop = data.shopName ?? 'Assan Jewel';
    if (Platform.isAndroid) {
      const channel = MethodChannel('whatsapp_share');
      try {
        await channel.invokeMethod('shareToWhatsApp', {
          'phone': clean,
          'filePath': filePath,
          'message': 'Receipt from $shop',
        });
        return;
      } catch (_) {}
    }
    final url = Uri.parse('https://wa.me/$clean');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
    await Share.shareXFiles([XFile(filePath)], text: 'Receipt from $shop');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      maxChildSize: 0.96,
      minChildSize: 0.6,
      expand: false,
      builder: (_, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: DsColors.surface0,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: DsSpacing.sm),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DsColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _Header(invoice: data.invoiceNumber),
              const Divider(height: 1, color: DsColors.divider),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    DsSpacing.lg,
                    DsSpacing.md,
                    DsSpacing.lg,
                    DsSpacing.lg,
                  ),
                  child: _ReceiptBody(data: data),
                ),
              ),
              const Divider(height: 1, color: DsColors.divider),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  DsSpacing.md,
                  DsSpacing.sm,
                  DsSpacing.md,
                  DsSpacing.sm + bottomInset,
                ),
                child: _Footer(
                  printing: _printing,
                  saving: _saving,
                  sharing: _sharing,
                  onPrint: _print,
                  onSave: _save,
                  onWhatsapp: _whatsapp,
                  onDone: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.invoice});
  final String? invoice;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg,
        DsSpacing.sm,
        DsSpacing.sm,
        DsSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: DsColors.success.withValues(alpha: .14),
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: DsColors.success,
              size: 20,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Sale complete', style: DsType.h3()),
                Text(
                  'Invoice #${invoice ?? "—"}',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.data});
  final ReceiptData data;

  @override
  Widget build(BuildContext context) {
    final cur = data.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              Text(
                data.shopName ?? 'Assan Jewel',
                style: DsType.h2(),
                textAlign: TextAlign.center,
              ),
              if ((data.shopAddress ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    data.shopAddress!,
                    style: DsType.small(color: DsColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              if ((data.shopPhone ?? '').isNotEmpty)
                Text(
                  data.shopPhone!,
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              const SizedBox(height: DsSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.md,
                  vertical: DsSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .12),
                  borderRadius: DsRadius.smR,
                ),
                child: Text(
                  data.receiptTitle,
                  style: DsType.smallStrong(color: DsColors.gold700)
                      .copyWith(letterSpacing: 1.4),
                ),
              ),
              if ((data.headerNote ?? '').isNotEmpty) ...[
                const SizedBox(height: DsSpacing.sm),
                Text(
                  data.headerNote!,
                  style: DsType.small(color: DsColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: DsSpacing.md),
        const Divider(height: 1, color: DsColors.divider),
        const SizedBox(height: DsSpacing.md),
        _MetaRow(label: 'INVOICE', value: '#${data.invoiceNumber ?? "—"}'),
        _MetaRow(label: 'DATE', value: data.date ?? '—'),
        if ((data.customerName ?? '').isNotEmpty)
          _MetaRow(label: 'CUSTOMER', value: data.customerName!),
        if ((data.customerPhone ?? '').isNotEmpty)
          _MetaRow(label: 'PHONE', value: data.customerPhone!),
        const SizedBox(height: DsSpacing.md),
        const Divider(height: 1, color: DsColors.divider),
        const SizedBox(height: DsSpacing.md),
        for (final item in data.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: DsType.bodyStrong()),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.detail,
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                    Text(
                      '$cur ${item.price.toStringAsFixed(0)}',
                      style: DsType.bodyStrong(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: DsSpacing.md),
        const Divider(height: 1, color: DsColors.divider),
        const SizedBox(height: DsSpacing.md),
        _SummaryRow(
          label: 'Subtotal',
          value: '$cur ${data.subTotal.toStringAsFixed(0)}',
        ),
        if (data.discount > 0)
          _SummaryRow(
            label: 'Discount',
            value: '$cur ${data.discount.toStringAsFixed(0)}',
          ),
        if ((data.taxRate ?? 0) > 0)
          _SummaryRow(
            label: data.taxLabel ?? 'Tax',
            value: '$cur ${data.taxAmount.toStringAsFixed(0)}',
          ),
        _SummaryRow(
          label: 'Grand total',
          value: '$cur ${data.grandTotal.toStringAsFixed(0)}',
          bold: true,
        ),
        _SummaryRow(
          label: 'Paid',
          value: '$cur ${data.paidAmount.toStringAsFixed(0)}',
          tone: DsColors.success,
        ),
        if (data.remaining > 0)
          _SummaryRow(
            label: 'Remaining',
            value: '$cur ${data.remaining.toStringAsFixed(0)}',
            tone: DsColors.danger,
          ),
        if ((data.footerMessage ?? '').isNotEmpty) ...[
          const SizedBox(height: DsSpacing.md),
          const Divider(height: 1, color: DsColors.divider),
          const SizedBox(height: DsSpacing.md),
          Text(
            data.footerMessage!,
            style: DsType.small(color: DsColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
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
              style: DsType.bodyStrong(),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.tone,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final color = tone ?? DsColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold
                ? DsType.bodyStrong(color: color)
                : DsType.body(color: color),
          ),
          Text(
            value,
            style: bold
                ? DsType.bodyStrong(color: color)
                : DsType.body(color: color),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.printing,
    required this.saving,
    required this.sharing,
    required this.onPrint,
    required this.onSave,
    required this.onWhatsapp,
    required this.onDone,
  });

  final bool printing;
  final bool saving;
  final bool sharing;
  final VoidCallback onPrint;
  final VoidCallback onSave;
  final VoidCallback onWhatsapp;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: AppButton.ghost(
                label: 'Print',
                icon: Icons.print_outlined,
                isLoading: printing,
                onPressed: onPrint,
                fullWidth: true,
              ),
            ),
            const SizedBox(width: DsSpacing.sm),
            Expanded(
              child: AppButton.ghost(
                label: 'Save PDF',
                icon: Icons.picture_as_pdf_outlined,
                isLoading: saving,
                onPressed: onSave,
                fullWidth: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.sm),
        Row(
          children: [
            Expanded(
              child: AppButton.ghost(
                label: 'WhatsApp',
                icon: Icons.share_outlined,
                isLoading: sharing,
                onPressed: onWhatsapp,
                fullWidth: true,
              ),
            ),
            const SizedBox(width: DsSpacing.sm),
            Expanded(
              child: AppButton.primary(
                label: 'Done',
                icon: Icons.check_rounded,
                onPressed: onDone,
                fullWidth: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
