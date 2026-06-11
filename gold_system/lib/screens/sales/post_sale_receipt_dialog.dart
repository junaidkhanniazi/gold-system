import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/receipt_data.dart';
import '../../services/receipt_pdf_service.dart';

/// Premium "Sale completed" dialog shown immediately after a sale is
/// recorded. Renders a live preview that matches the printed PDF, plus
/// four actions: Print · Save PDF · WhatsApp · Done.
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

  ReceiptData get data => widget.data;

  Future<void> _print() async {
    setState(() => _printing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: 'A4',
      );
      await ReceiptPdfService.printReceiptPdf(bytes);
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
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: 'A4',
      );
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
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: 'A4',
      );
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
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  DsSpacing.xxl,
                  DsSpacing.lg,
                  DsSpacing.xxl,
                  DsSpacing.xxl,
                ),
                child: _ReceiptPreview(data: data),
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
            icon: FontAwesomeIcons.whatsapp,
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

// ════════════════════════════════════════════════════════════════════════
// In-app preview that mirrors the printed PDF
// ════════════════════════════════════════════════════════════════════════
class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({required this.data});
  final ReceiptData data;

  static final _money = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    final cur = data.currency ?? 'Rs';
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _previewHeader(cur),
          const SizedBox(height: DsSpacing.lg),
          _billTo(),
          const SizedBox(height: DsSpacing.lg),
          _itemsTable(cur),
          const SizedBox(height: DsSpacing.md),
          _totals(cur),
          const SizedBox(height: DsSpacing.lg),
          _balanceBar(cur),
          if ((data.footerMessage ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.lg),
            Center(
              child: Text(
                data.footerMessage!,
                style: DsType.bodyStrong(color: DsColors.gold700),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if ((data.terms ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.md,
                vertical: DsSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: DsColors.surface2,
                borderRadius: DsRadius.smR,
              ),
              child: Text(
                data.terms!,
                style: DsType.small(color: DsColors.textSecondary)
                    .copyWith(height: 1.45, fontSize: 10),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewHeader(String cur) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (data.showShopLogo) ...[
                Container(
                  width: 36,
                  height: 36,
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
                    style: DsType.wordmark(size: 18, color: DsColors.ink900),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (data.shopName ?? 'Assan Jewel').toUpperCase(),
                      style: DsType.h3(),
                    ),
                    if ((data.headerNote ?? '').isNotEmpty)
                      Text(
                        data.headerNote!,
                        style: DsType.small(color: DsColors.gold700)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                    if ((data.shopAddress ?? '').isNotEmpty)
                      Text(
                        data.shopAddress!,
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    if ((data.shopPhone ?? '').isNotEmpty)
                      Text(
                        data.shopPhone!,
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: DsSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: DsColors.gold50,
            borderRadius: DsRadius.mdR,
            border: Border.all(color: DsColors.gold300, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.receiptTitle.toUpperCase(),
                style: DsType.label(color: DsColors.gold700),
              ),
              const SizedBox(height: 2),
              Text(
                data.invoiceNumber ?? '—',
                style: DsType.bodyStrong(),
              ),
              if ((data.date ?? '').isNotEmpty)
                Text(
                  data.date!,
                  style: DsType.small(color: DsColors.textSecondary),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _billTo() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.md,
        vertical: DsSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: DsColors.border, width: 1),
        borderRadius: DsRadius.mdR,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'BILL TO',
                  style: DsType.label(color: DsColors.gold700),
                ),
                const SizedBox(height: 2),
                Text(
                  data.customerName ?? 'Walk-in customer',
                  style: DsType.bodyStrong(),
                ),
                if ((data.customerPhone ?? '').isNotEmpty)
                  Text(
                    data.customerPhone!,
                    style: DsType.small(color: DsColors.textSecondary),
                  ),
              ],
            ),
          ),
          if ((data.paymentStatus ?? '').isNotEmpty)
            AppChip(
              label: data.paymentStatus!.toUpperCase(),
              tone: _statusTone(data.paymentStatus!),
              dense: true,
              showDot: false,
            ),
        ],
      ),
    );
  }

  Widget _itemsTable(String cur) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: DsColors.border, width: 1),
        borderRadius: DsRadius.mdR,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.md,
              vertical: DsSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: DsColors.gold50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text('#', style: DsType.label(color: DsColors.gold700)),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'ITEM',
                    style: DsType.label(color: DsColors.gold700),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'DETAILS',
                    style: DsType.label(color: DsColors.gold700),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'AMOUNT',
                    style: DsType.label(color: DsColors.gold700),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < data.items.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.md,
                vertical: DsSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: i.isEven ? DsColors.surface0 : DsColors.surface1,
                border: const Border(
                  top: BorderSide(color: DsColors.border, width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      data.items[i].name,
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      data.items[i].detail,
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '$cur ${_money.format(data.items[i].price.round())}',
                      style: DsType.bodyStrong(),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _totals(String cur) {
    final lines = <(String, String, bool)>[
      ('Subtotal', '$cur ${_money.format(data.subTotal.round())}', false),
      if (data.discount > 0)
        ('Discount', '- $cur ${_money.format(data.discount.round())}', false),
      if (data.taxAmount > 0 && (data.taxLabel ?? '').isNotEmpty)
        (
          '${data.taxLabel}'
              '${data.taxRate != null ? " (${data.taxRate!.toStringAsFixed(data.taxRate! % 1 == 0 ? 0 : 2)}%)" : ""}',
          '$cur ${_money.format(data.taxAmount.round())}',
          false
        ),
    ];
    return Row(
      children: [
        const Spacer(flex: 2),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.$1,
                          style: DsType.small(color: DsColors.textSecondary),
                        ),
                      ),
                      Text(line.$2, style: DsType.mono()),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              const Divider(height: 1, color: DsColors.border),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'GRAND TOTAL',
                      style: DsType.label(color: DsColors.ink900),
                    ),
                  ),
                  Text(
                    '$cur ${_money.format(data.grandTotal.round())}',
                    style: DsType.bodyStrong(color: DsColors.gold700)
                        .copyWith(fontSize: 16),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _balanceBar(String cur) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.md,
      ),
      decoration: BoxDecoration(
        color: DsColors.ink900,
        borderRadius: DsRadius.mdR,
      ),
      child: Row(
        children: [
          _balanceCell(
            'PAID',
            '$cur ${_money.format(data.paidAmount.round())}',
            DsColors.success,
          ),
          _balanceDivider(),
          _balanceCell(
            'REMAINING',
            '$cur ${_money.format(data.remaining.round())}',
            data.remaining > 0 ? DsColors.danger : DsColors.success,
          ),
          _balanceDivider(),
          _balanceCell(
            'TOTAL',
            '$cur ${_money.format(data.grandTotal.round())}',
            DsColors.gold400,
          ),
        ],
      ),
    );
  }

  Widget _balanceCell(String label, String value, Color accent) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: DsType.label(color: DsColors.onInkLow)),
          const SizedBox(height: 2),
          Text(
            value,
            style: DsType.bodyStrong(color: accent).copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _balanceDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: DsSpacing.md),
      color: DsColors.ink700,
    );
  }

  AppChipTone _statusTone(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return AppChipTone.success;
      case 'partial':
      case 'partially paid':
        return AppChipTone.warning;
      default:
        return AppChipTone.danger;
    }
  }
}
