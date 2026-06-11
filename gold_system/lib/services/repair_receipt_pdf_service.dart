import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ── Repair Receipt Data Model ────────────────────────
class RepairReceiptData {
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? repairId;
  final String? date;
  final String? customerName;
  final String? customerPhone;
  final String? itemDescription;
  final double weight;
  final double charges;
  final String? status;
  final String? notes;

  const RepairReceiptData({
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.repairId,
    this.date,
    this.customerName,
    this.customerPhone,
    this.itemDescription,
    this.weight = 0,
    this.charges = 0,
    this.status,
    this.notes,
  });
}

// ── PDF Service ──────────────────────────────────────
class RepairReceiptPdfService {
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _green = PdfColor(0.180, 0.800, 0.443);
  static const _blue = PdfColor(0.118, 0.533, 0.898);

  static Future<Uint8List> generate(RepairReceiptData data) async {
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
            _repairDetailsSection(data, cur),
            pw.SizedBox(height: 16),
            if (data.notes?.isNotEmpty == true) ...[
              _notesSection(data),
              pw.SizedBox(height: 16),
            ],
            _chargesBar(data, cur),
            pw.SizedBox(height: 12),
            _footer(data),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ── TOP ─────────────────────────────────────────────
  static pw.Widget _topSection(RepairReceiptData data) {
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
              'Repair',
              style: pw.TextStyle(
                fontSize: 24,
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
  static pw.Widget _metaSection(RepairReceiptData data) {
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
            _metaRow('Repair ID', '#${data.repairId ?? "N/A"}'),
            pw.SizedBox(height: 4),
            _metaRow('Date', data.date ?? ''),
            if (data.status?.isNotEmpty == true) ...[
              pw.SizedBox(height: 6),
              _statusBadge(data.status!),
            ],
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

  static pw.Widget _statusBadge(String status) {
    final isDone =
        status.toLowerCase() == 'completed' ||
        status.toLowerCase() == 'done' ||
        status.toLowerCase() == 'ready';
    final color = isDone ? _green : _blue;
    final bg = isDone
        ? const PdfColor(0.878, 0.976, 0.914)
        : const PdfColor(0.878, 0.937, 0.996);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: pw.BoxDecoration(
        color: bg,
        border: pw.Border.all(color: color, width: 0.7),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        status.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // ── REPAIR DETAILS ───────────────────────────────────
  static pw.Widget _repairDetailsSection(RepairReceiptData data, String cur) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'REPAIR DETAILS',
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
        _detailRow('Item', data.itemDescription ?? '-'),
        _detailRow('Weight', '${data.weight.toStringAsFixed(3)} g'),
        _detailRow(
          'Repair Charges',
          '$cur ${data.charges.toStringAsFixed(0)}',
          bold: true,
          valueColor: _gold,
        ),
      ],
    );
  }

  // ── NOTES ────────────────────────────────────────────
  static pw.Widget _notesSection(RepairReceiptData data) {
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

  // ── CHARGES BAR ─────────────────────────────────────
  static pw.Widget _chargesBar(RepairReceiptData data, String cur) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: _gold,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Total Charges',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            '$cur ${data.charges.toStringAsFixed(0)}',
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
  static pw.Widget _footer(RepairReceiptData data) {
    return pw.Text(
      'Thank you for your business  ${data.shopName ?? "Gold System"}',
      style: const pw.TextStyle(fontSize: 9, color: _grey),
      textAlign: pw.TextAlign.center,
    );
  }
}
