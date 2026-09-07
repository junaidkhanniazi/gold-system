import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:assan_jewel/core/app_icons.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/receipt_data.dart';
import '../../providers/settings_provider.dart';
import '../../services/receipt_pdf_service.dart';
import '../widgets/receipt_preview_dialog.dart';

/// "Sale completed" dialog shown immediately after a sale is recorded.
///
/// The body is the **actual generated PDF**, rasterised by the `printing`
/// package, with the paper size (A4 / 80 mm / 58 mm) switchable inline.
/// It used to be a Flutter re-drawing of the receipt, which drifted from
/// what the printer produced — receipt settings appeared to apply on
/// screen while the paper told a different story.
///
/// Pass [data] (assembled via `ReceiptBuilder.fromSale`). Returns when
/// the user dismisses or taps Done.
class PostSaleReceiptDialog extends StatefulWidget {
  const PostSaleReceiptDialog({super.key, required this.data});

  final ReceiptData data;

  static Future<void> show(BuildContext context, ReceiptData data) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: DsColors.scrim,
      builder: (_) => PostSaleReceiptDialog(data: data),
    );
  }

  @override
  State<PostSaleReceiptDialog> createState() => _PostSaleReceiptDialogState();
}

class _PostSaleReceiptDialogState extends State<PostSaleReceiptDialog> {
  bool _printing = false;
  bool _saving = false;
  bool _sharing = false;
  String _format = 'A4';

  ReceiptData get data => widget.data;

  @override
  void initState() {
    super.initState();
    _format = context.read<SettingsProvider>().receiptFormat;
  }

  Future<Uint8List> _bytes() => ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: _format,
      );

  Future<void> _selectFormat(String format) async {
    if (format == _format) return;
    setState(() => _format = format);
    await context.read<SettingsProvider>().setReceiptFormat(format);
  }

  Future<void> _print() async {
    setState(() => _printing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _bytes();
      await ReceiptPdfService.printReceiptPdf(bytes, printerType: _format);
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
      Directory dir;
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        dir = await getApplicationDocumentsDirectory();
      } else {
        dir = await getTemporaryDirectory();
      }
      final path =
          '${dir.path}${Platform.pathSeparator}Receipt_${data.invoiceNumber ?? "sale"}.pdf';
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
    final msg = Uri.encodeComponent('Receipt from $shop');
    final url = Uri.parse('https://wa.me/$clean?text=$msg');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
      if (Platform.isWindows) {
        Process.run('explorer.exe', ['/select,', filePath.replaceAll('/', '\\')]);
      } else if (Platform.isMacOS) {
        Process.run('open', ['-R', filePath]);
      }
    } else {
      throw Exception('WhatsApp not available.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DsColors.surface0,
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 820),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            ReceiptFormatBar(
              selected: _format,
              onSelected: _selectFormat,
            ),
            Expanded(
              child: ReceiptPdfPreview(
                format: _format,
                buildBytes: _bytes,
              ),
            ),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xxl,
        DsSpacing.xxl,
        DsSpacing.xxl,
        DsSpacing.lg,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [DsColors.gold50, DsColors.surface0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: DsColors.success,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_rounded,
              color: DsColors.surface0,
              size: 24,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Sale recorded', style: DsType.h2()),
                const SizedBox(height: 2),
                Text(
                  data.invoiceNumber == null
                      ? 'Receipt is ready to print or share.'
                      : 'Invoice ${data.invoiceNumber} · Rs ${_money(data.grandTotal)}',
                  style: DsType.body(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    final hasPhone = (data.customerPhone ?? '').trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.lg,
      ),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(top: BorderSide(color: DsColors.border, width: 1)),
      ),
      child: Row(
        children: [
          AppButton.secondary(
            label: 'Save PDF',
            icon: Icons.picture_as_pdf_outlined,
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(width: DsSpacing.sm),
          AppButton.secondary(
            label: 'WhatsApp',
            icon: AppIcons.whatsapp,
            isLoading: _sharing,
            tooltip: hasPhone
                ? 'Send receipt to ${data.customerPhone}'
                : 'Customer phone not on file',
            onPressed: (_sharing || !hasPhone) ? null : _whatsapp,
          ),
          const Spacer(),
          AppButton.ghost(
            label: 'Done',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: DsSpacing.sm),
          AppButton.primary(
            label: 'Print',
            icon: Icons.print_rounded,
            isLoading: _printing,
            onPressed: _printing ? null : _print,
          ),
        ],
      ),
    );
  }

  static String _money(double v) {
    return NumberFormat.decimalPattern().format(v.round());
  }
}
