import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ── Exchange Receipt Data model ──────────────────────
class ExchangeReceiptData {
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? exchangeId;
  final String? date;
  final String? customerName;
  final String? customerPhone;
  // Old Gold
  final double oldGoldWeight;
  final String? oldGoldPurity;
  final double oldGoldRate;
  final double oldGoldValue;
  // New Item
  final double newItemPrice;
  final double balanceAmount;
  final String? notes;

  const ExchangeReceiptData({
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.exchangeId,
    this.date,
    this.customerName,
    this.customerPhone,
    this.oldGoldWeight = 0,
    this.oldGoldPurity,
    this.oldGoldRate = 0,
    this.oldGoldValue = 0,
    this.newItemPrice = 0,
    this.balanceAmount = 0,
    this.notes,
  });
}

// ── PDF Service ──────────────────────────────────────
class ExchangeReceiptPdfService {
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _border = PdfColor(0.878, 0.878, 0.878);
  static const _green = PdfColor(0.180, 0.800, 0.443);
  static const _red = PdfColor(0.906, 0.298, 0.235);

  static Future<Uint8List> generate(ExchangeReceiptData data) async {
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
            _oldGoldSection(data, cur),
            pw.SizedBox(height: 14),
            _newItemSection(data, cur),
            pw.SizedBox(height: 16),
            if (data.notes?.isNotEmpty == true) ...[
              _notesSection(data),
              pw.SizedBox(height: 16),
            ],
            _balanceBar(data, cur),
            pw.SizedBox(height: 12),
            _footer(data),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ── TOP ─────────────────────────────────────────────
  static pw.Widget _topSection(ExchangeReceiptData data) {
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
              'Gold Exchange',
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
            pw.Text(
              'Receipt',
              style: pw.TextStyle(
                fontSize: 13,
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
  static pw.Widget _metaSection(ExchangeReceiptData data) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                'CUSTOMER',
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
            _metaRow('Exchange ID', '#${data.exchangeId ?? "N/A"}'),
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

  // ── OLD GOLD SECTION ────────────────────────────────
  static pw.Widget _oldGoldSection(ExchangeReceiptData data, String cur) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        // Section header
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'OLD GOLD DETAILS',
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
        // Rows
        _detailRow('Weight', '${data.oldGoldWeight.toStringAsFixed(2)} g'),
        _detailRow('Purity', data.oldGoldPurity ?? '-'),
        _detailRow(
          'Gold Rate',
          '$cur ${data.oldGoldRate.toStringAsFixed(0)} / g',
        ),
        _detailRow(
          'Gold Value',
          '$cur ${data.oldGoldValue.toStringAsFixed(0)}',
          bold: true,
          valueColor: _gold,
        ),
      ],
    );
  }

  // ── NEW ITEM SECTION ─────────────────────────────────
  static pw.Widget _newItemSection(ExchangeReceiptData data, String cur) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'NEW JEWELLERY',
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
        _detailRow(
          'New Item Price',
          '$cur ${data.newItemPrice.toStringAsFixed(0)}',
        ),
        _detailRow(
          'Old Gold Value',
          '$cur ${data.oldGoldValue.toStringAsFixed(0)}',
          valueColor: _green,
        ),
      ],
    );
  }

  // ── NOTES ────────────────────────────────────────────
  static pw.Widget _notesSection(ExchangeReceiptData data) {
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
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.bold,
              color: valueColor ?? _dark,
            ),
          ),
        ],
      ),
    );
  }

  // ── BALANCE BAR ─────────────────────────────────────
  static pw.Widget _balanceBar(ExchangeReceiptData data, String cur) {
    final isPositive = data.balanceAmount >= 0;
    final barColor = isPositive ? _gold : _red;
    final label = isPositive ? 'Balance to Pay' : 'Refund to Customer';

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: barColor,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            '$cur ${data.balanceAmount.abs().toStringAsFixed(0)}',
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
  static pw.Widget _footer(ExchangeReceiptData data) {
    return pw.Text(
      'Thank you for your business  ${data.shopName ?? "Gold System"}',
      style: const pw.TextStyle(fontSize: 9, color: _grey),
      textAlign: pw.TextAlign.center,
    );
  }
}
