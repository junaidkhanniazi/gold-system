import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ── Old Gold Receipt Data Model ──────────────────────
class OldGoldReceiptData {
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? purchaseId;
  final String? date;
  final String? customerName;
  final String? customerPhone;
  // Gold details
  final double grossWeight;
  final double deductions;
  final double finalWeight;
  final String? purity;
  final double rateUsed;
  final double totalPaid;
  final String? notes;

  const OldGoldReceiptData({
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.purchaseId,
    this.date,
    this.customerName,
    this.customerPhone,
    this.grossWeight = 0,
    this.deductions = 0,
    this.finalWeight = 0,
    this.purity,
    this.rateUsed = 0,
    this.totalPaid = 0,
    this.notes,
  });
}

// ── PDF Service ──────────────────────────────────────
class OldGoldReceiptPdfService {
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _green = PdfColor(0.180, 0.800, 0.443);

  static Future<Uint8List> generate(OldGoldReceiptData data) async {
    final pdf = pw.Document();
    final cur = data.currency ?? 'Rs';

    final ttf = await PdfGoogleFonts.poppinsRegular();
    final ttfBold = await PdfGoogleFonts.poppinsSemiBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 28),
        theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _topSection(data),
            pw.SizedBox(height: 4),
            pw.Container(height: 2.5, color: _gold),
            pw.SizedBox(height: 14),
            _metaSection(data),
            pw.SizedBox(height: 16),
            _goldDetailsSection(data, cur),
            pw.SizedBox(height: 16),
            if (data.notes?.isNotEmpty == true) ...[
              _notesSection(data),
              pw.SizedBox(height: 16),
            ],
            _paymentBar(data, cur),
            pw.SizedBox(height: 12),
            _footer(data),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ── TOP ─────────────────────────────────────────────
  static pw.Widget _topSection(OldGoldReceiptData data) {
    final raw = (data.shopName ?? 'GS').trim().split(RegExp(r'\s+'));
    final initials = raw
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              'Old Gold',
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
            pw.Text(
              'Purchase Receipt',
              style: pw.TextStyle(
                fontSize: 12,
                color: _gold,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  data.shopName ?? 'Gold System',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _dark,
                  ),
                ),
                if (data.shopPhone?.isNotEmpty == true)
                  pw.Text(
                    data.shopPhone!,
                    style: const pw.TextStyle(fontSize: 9, color: _grey),
                  ),
                if (data.shopAddress?.isNotEmpty == true)
                  pw.Text(
                    data.shopAddress!,
                    style: const pw.TextStyle(fontSize: 9, color: _grey),
                  ),
              ],
            ),
            pw.SizedBox(width: 8),
            pw.Container(
              width: 38,
              height: 38,
              decoration: const pw.BoxDecoration(
                color: _gold,
                shape: pw.BoxShape.circle,
              ),
              alignment: pw.Alignment.center,
              child: pw.Text(
                initials,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── META ────────────────────────────────────────────
  static pw.Widget _metaSection(OldGoldReceiptData data) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                'SELLER',
                style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: _gold,
                  letterSpacing: 1.2,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                data.customerName ?? 'Walk-in Customer',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
              if (data.customerPhone?.isNotEmpty == true) ...[
                pw.SizedBox(height: 3),
                pw.Text(
                  data.customerPhone!,
                  style: const pw.TextStyle(fontSize: 9, color: _grey),
                ),
              ],
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _metaRow('Purchase ID', '#${data.purchaseId ?? "N/A"}'),
            pw.SizedBox(height: 4),
            _metaRow('Date', data.date ?? ''),
          ],
        ),
      ],
    );
  }

  static pw.Widget _metaRow(String label, String value) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          '$label: ',
          style: const pw.TextStyle(fontSize: 9, color: _grey),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: _dark,
          ),
        ),
      ],
    );
  }

  // ── GOLD DETAILS ────────────────────────────────────
  static pw.Widget _goldDetailsSection(OldGoldReceiptData data, String cur) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'GOLD DETAILS',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _gold,
              letterSpacing: 0.8,
            ),
          ),
        ),
        pw.Container(height: 1.5, color: _gold),
        pw.SizedBox(height: 2),
        _detailRow('Gross Weight', '${data.grossWeight.toStringAsFixed(3)} g'),
        _detailRow('Deductions', '${data.deductions.toStringAsFixed(3)} g'),
        _detailRow(
          'Final Weight',
          '${data.finalWeight.toStringAsFixed(3)} g',
          bold: true,
        ),
        if (data.purity?.isNotEmpty == true) _detailRow('Purity', data.purity!),
        _detailRow('Rate Used', '$cur ${data.rateUsed.toStringAsFixed(0)} / g'),
        _detailRow(
          'Total Amount',
          '$cur ${data.totalPaid.toStringAsFixed(0)}',
          bold: true,
          valueColor: _gold,
        ),
      ],
    );
  }

  // ── NOTES ────────────────────────────────────────────
  static pw.Widget _notesSection(OldGoldReceiptData data) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          'Notes',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: _grey,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          data.notes!,
          style: const pw.TextStyle(fontSize: 9, color: _grey),
        ),
      ],
    );
  }

  // ── DETAIL ROW ───────────────────────────────────────
  static pw.Widget _detailRow(
    String label,
    String value, {
    bool bold = false,
    PdfColor? valueColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: _grey)),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: bold ? 11 : 10,
              fontWeight: pw.FontWeight.bold,
              color: valueColor ?? _dark,
            ),
          ),
        ],
      ),
    );
  }

  // ── PAYMENT BAR ──────────────────────────────────────
  static pw.Widget _paymentBar(OldGoldReceiptData data, String cur) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: _gold,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Amount Paid',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            '$cur ${data.totalPaid.toStringAsFixed(0)}',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ── FOOTER ──────────────────────────────────────────
  static pw.Widget _footer(OldGoldReceiptData data) {
    return pw.Text(
      'Thank you for your business  ${data.shopName ?? "Gold System"}',
      style: const pw.TextStyle(fontSize: 9, color: _grey),
      textAlign: pw.TextAlign.center,
    );
  }
}
