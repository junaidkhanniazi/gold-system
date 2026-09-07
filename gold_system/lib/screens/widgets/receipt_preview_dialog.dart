import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/receipt_data.dart';
import '../../providers/settings_provider.dart';
import '../../services/receipt_pdf_service.dart';

/// Print preview for a receipt.
///
/// The preview is the *actual generated PDF*, rasterised by the `printing`
/// package — not a Flutter re-drawing of it. That is the whole point: a
/// hand-built preview drifts from the printed output the moment either
/// side changes, which is how receipt settings came to look applied on
/// screen but missing on paper.
///
/// Switching paper size re-renders immediately and, unless
/// [rememberFormat] is false, is saved as the shop's default so every
/// later receipt prints the same way.
class ReceiptPreviewDialog extends StatefulWidget {
  const ReceiptPreviewDialog({
    super.key,
    required this.data,
    this.initialFormat,
    this.rememberFormat = true,
    this.title = 'Receipt preview',
  });

  final ReceiptData data;

  /// Paper size to open on. Defaults to the saved shop preference.
  final String? initialFormat;

  /// Persist a format change as the shop default.
  final bool rememberFormat;

  final String title;

  static Future<void> show(
    BuildContext context,
    ReceiptData data, {
    String? initialFormat,
    bool rememberFormat = true,
    String title = 'Receipt preview',
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: DsColors.scrim,
      builder: (_) => ReceiptPreviewDialog(
        data: data,
        initialFormat: initialFormat,
        rememberFormat: rememberFormat,
        title: title,
      ),
    );
  }

  @override
  State<ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends State<ReceiptPreviewDialog> {
  late String _format;
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    _format = ReceiptPdfService.normalizeFormat(
      widget.initialFormat ??
          context.read<SettingsProvider>().receiptFormat,
    );
  }

  Future<Uint8List> _build() => ReceiptPdfService.generateWithPrinterType(
        widget.data,
        printerType: _format,
      );

  Future<void> _selectFormat(String format) async {
    if (format == _format) return;
    setState(() => _format = format);
    if (widget.rememberFormat && mounted) {
      await context.read<SettingsProvider>().setReceiptFormat(format);
    }
  }

  Future<void> _print() async {
    setState(() => _printing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _build();
      await ReceiptPdfService.printReceiptPdf(bytes, printerType: _format);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Print failed: $e')));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DsColors.surface0,
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 820),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            ReceiptFormatBar(selected: _format, onSelected: _selectFormat),
            Expanded(
              child: ReceiptPdfPreview(format: _format, buildBytes: _build),
            ),
            _actions(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xxl,
        DsSpacing.xl,
        DsSpacing.lg,
        DsSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.title, style: DsType.h2()),
                const SizedBox(height: 2),
                Text(
                  'This is the exact PDF that will be printed or shared.',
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

  Widget _actions() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.lg,
      ),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(top: BorderSide(color: DsColors.border)),
      ),
      child: Row(
        children: [
          AppButton.secondary(
            label: 'Save / share PDF',
            icon: Icons.picture_as_pdf_outlined,
            onPressed: () async {
              final bytes = await _build();
              await Printing.sharePdf(
                bytes: bytes,
                filename:
                    'Receipt_${widget.data.invoiceNumber ?? "receipt"}.pdf',
              );
            },
          ),
          const Spacer(),
          AppButton.ghost(
            label: 'Close',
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
}

/// Paper-size selector shared by every receipt surface, so the shop's
/// choice is offered and stored identically wherever a receipt is shown.
class ReceiptFormatBar extends StatelessWidget {
  const ReceiptFormatBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.label = 'PAPER SIZE',
  });

  final String selected;
  final ValueChanged<String> onSelected;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.md,
      ),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: DsColors.border),
          bottom: BorderSide(color: DsColors.border),
        ),
      ),
      child: Row(
        children: [
          Text(label, style: DsType.label(color: DsColors.textSecondary)),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Wrap(
              spacing: DsSpacing.sm,
              runSpacing: DsSpacing.sm,
              children: [
                for (final f in ReceiptPdfService.formats)
                  _FormatChip(
                    label: ReceiptPdfService.formatLabels[f] ?? f,
                    selected: f == selected,
                    onTap: () => onSelected(f),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rasterised view of the real PDF at [format].
class ReceiptPdfPreview extends StatelessWidget {
  const ReceiptPdfPreview({
    super.key,
    required this.format,
    required this.buildBytes,
  });

  final String format;

  /// Produces the PDF bytes for [format].
  final Future<Uint8List> Function() buildBytes;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: DsColors.surface2,
      child: PdfPreview(
        // Keyed on the format so switching paper size forces a rebuild
        // instead of leaving the previous render on screen.
        key: ValueKey(format),
        build: (_) => buildBytes(),
        initialPageFormat: ReceiptPdfService.getPageFormat(format),
        useActions: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        maxPageWidth: 620,
        loadingWidget: const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(DsSpacing.xxl),
            child: Text(
              'Could not render the receipt:\n$error',
              textAlign: TextAlign.center,
              style: DsType.body(color: DsColors.danger),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DsColors.gold50 : DsColors.surface0,
      borderRadius: DsRadius.smR,
      child: InkWell(
        onTap: onTap,
        borderRadius: DsRadius.smR,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: DsSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: DsRadius.smR,
            border: Border.all(
              color: selected ? DsColors.gold500 : DsColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 15,
                color: selected ? DsColors.gold700 : DsColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: selected
                    ? DsType.bodyStrong(color: DsColors.gold800)
                    : DsType.body(color: DsColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page format helper re-exported for callers that only need the geometry.
PdfPageFormat receiptPageFormat(String format) =>
    ReceiptPdfService.getPageFormat(format);
