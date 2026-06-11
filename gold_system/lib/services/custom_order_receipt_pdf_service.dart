import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ── Custom Order Receipt Data Model ─────────────────
class CustomOrderReceiptData {
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? orderId;
  final String? date;
  final String? deliveryDate;
  final String? customerName;
  final String? customerPhone;
  final String? karigarName;
  final String? itemDescription;
  final double estimatedWeight;
  final double advancePaid;
  final double totalAmount;
  final String? status;
  final String? notes;

  const CustomOrderReceiptData({
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.orderId,
    this.date,
    this.deliveryDate,
    this.customerName,
    this.customerPhone,
    this.karigarName,
    this.itemDescription,
    this.estimatedWeight = 0,
    this.advancePaid = 0,
    this.totalAmount = 0,
    this.status,
    this.notes,
  });
}

// ── PDF Service ──────────────────────────────────────
class CustomOrderReceiptPdfService {
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _green = PdfColor(0.180, 0.800, 0.443);
  static const _red = PdfColor(0.906, 0.298, 0.235);
  static const _purple = PdfColor(0.427, 0.259, 0.769);

  static Future<Uint8List> generate(CustomOrderReceiptData data) async {
    final pdf = pw.Document();
    final cur = data.currency ?? 'Rs';
    final remaining = data.totalAmount - data.advancePaid;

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
            _orderDetailsSection(data, cur),
            pw.SizedBox(height: 14),
            _paymentSection(data, cur, remaining),
            pw.SizedBox(height: 16),
            if (data.notes?.isNotEmpty == true) ...[
              _notesSection(data),
              pw.SizedBox(height: 16),
            ],
            _balanceBar(data, cur, remaining),
            pw.SizedBox(height: 12),
            _footer(data),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ── TOP ─────────────────────────────────────────────
  static pw.Widget _topSection(CustomOrderReceiptData data) {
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
              'Custom Order',
              style: pw.TextStyle(
                fontSize: 20,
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
  static pw.Widget _metaSection(CustomOrderReceiptData data) {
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
            _metaRow('Order ID', '#${data.orderId ?? "N/A"}'),
            pw.SizedBox(height: 4),
            _metaRow('Date', data.date ?? ''),
            if (data.deliveryDate?.isNotEmpty == true) ...[
              pw.SizedBox(height: 4),
              _metaRow('Delivery', data.deliveryDate!),
            ],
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
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: pw.BoxDecoration(
        color: const PdfColor(0.937, 0.906, 0.992),
        border: pw.Border.all(color: _purple, width: 0.7),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        status.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: _purple,
        ),
      ),
    );
  }

  // ── ORDER DETAILS ───────────────────────────────────
  static pw.Widget _orderDetailsSection(
    CustomOrderReceiptData data,
    String cur,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'ORDER DETAILS',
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
        if (data.itemDescription?.isNotEmpty == true)
          _detailRow('Item', data.itemDescription!),
        if (data.karigarName?.isNotEmpty == true)
          _detailRow('Karigar', data.karigarName!),
        _detailRow(
          'Est. Weight',
          '${data.estimatedWeight.toStringAsFixed(2)} g',
        ),
        _detailRow(
          'Total Amount',
          '$cur ${data.totalAmount.toStringAsFixed(0)}',
          bold: true,
          valueColor: _gold,
        ),
      ],
    );
  }

  // ── PAYMENT SECTION ──────────────────────────────────
  static pw.Widget _paymentSection(
    CustomOrderReceiptData data,
    String cur,
    double remaining,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _goldLight,
          child: pw.Text(
            'PAYMENT',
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
          'Advance Paid',
          '$cur ${data.advancePaid.toStringAsFixed(0)}',
          valueColor: _green,
        ),
        _detailRow(
          'Remaining',
          '$cur ${remaining.toStringAsFixed(0)}',
          valueColor: remaining > 0 ? _red : _green,
        ),
      ],
    );
  }

  // ── NOTES ────────────────────────────────────────────
  static pw.Widget _notesSection(CustomOrderReceiptData data) {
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

  // ── BALANCE BAR ──────────────────────────────────────
  static pw.Widget _balanceBar(
    CustomOrderReceiptData data,
    String cur,
    double remaining,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: _gold,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Balance Due',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            '$cur ${remaining.toStringAsFixed(0)}',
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
  static pw.Widget _footer(CustomOrderReceiptData data) {
    return pw.Text(
      'Thank you for your business  ${data.shopName ?? "Gold System"}',
      style: const pw.TextStyle(fontSize: 9, color: _grey),
      textAlign: pw.TextAlign.center,
    );
  }
}
