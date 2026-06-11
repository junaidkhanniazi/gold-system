// import 'dart:typed_data';
import 'package:flutter/foundation.dart';
// import 'package:pdf/pdf.dart';
// import 'package:pdf/widgets.dart' as pw;
// import 'package:printing/printing.dart';
// import '../models/receipt_data.dart';

// class ReceiptPdfService {
//   static const _gold = PdfColor(0.776, 0.655, 0.412);
//   static const _goldLight = PdfColor(0.980, 0.957, 0.910);
//   static const _dark = PdfColor(0.118, 0.118, 0.118);
//   static const _grey = PdfColor(0.467, 0.467, 0.467);
//   static const _border = PdfColor(0.878, 0.878, 0.878);
//   static const _bgStripe = PdfColor(0.969, 0.969, 0.969);
//   static const _green = PdfColor(0.180, 0.800, 0.443);
//   static const _red = PdfColor(0.906, 0.298, 0.235);

//   static Future<Uint8List> generate(ReceiptData data) async {
//     final pdf = pw.Document();
//     final cur = data.currency ?? 'Rs';

//     final ttf = await PdfGoogleFonts.poppinsRegular();
//     final ttfBold = await PdfGoogleFonts.poppinsSemiBold();

//     pdf.addPage(
//       pw.Page(
//         pageFormat: PdfPageFormat.a5,
//         margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 28),
//         theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
//         build: (_) => pw.Column(
//           crossAxisAlignment: pw.CrossAxisAlignment.stretch,
//           mainAxisSize: pw.MainAxisSize.min,
//           children: [
//             _topSection(data),
//             pw.SizedBox(height: 4),
//             pw.Container(height: 2.5, color: _gold),
//             pw.SizedBox(height: 14),
//             _metaSection(data),
//             pw.SizedBox(height: 14),
//             _tableSection(data, cur),
//             pw.SizedBox(height: 16),
//             _totalsSection(data, cur),
//             pw.SizedBox(height: 20),
//             _balanceBar(data, cur),
//             pw.SizedBox(height: 12),
//             _footer(data),
//           ],
//         ),
//       ),
//     );

//     return pdf.save();
//   }

//   // ── TOP SECTION ─────────────────────────────────────
//   static pw.Widget _topSection(ReceiptData data) {
//     final raw = (data.shopName ?? 'GS').trim().split(RegExp(r'\s+'));
//     final initials = raw
//         .take(2)
//         .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
//         .join();

//     return pw.Row(
//       mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//       crossAxisAlignment: pw.CrossAxisAlignment.center,
//       children: [
//         pw.Text(
//           'Invoice',
//           style: pw.TextStyle(
//             fontSize: 24,
//             fontWeight: pw.FontWeight.bold,
//             color: _dark,
//           ),
//         ),
//         pw.Row(
//           crossAxisAlignment: pw.CrossAxisAlignment.center,
//           children: [
//             pw.Column(
//               crossAxisAlignment: pw.CrossAxisAlignment.end,
//               mainAxisSize: pw.MainAxisSize.min,
//               children: [
//                 pw.Text(
//                   data.shopName ?? 'Gold System',
//                   style: pw.TextStyle(
//                     fontSize: 11,
//                     fontWeight: pw.FontWeight.bold,
//                     color: _dark,
//                   ),
//                 ),
//                 if (data.shopPhone?.isNotEmpty == true)
//                   pw.Text(
//                     data.shopPhone!,
//                     style: const pw.TextStyle(fontSize: 9, color: _grey),
//                   ),
//                 if (data.shopAddress?.isNotEmpty == true)
//                   pw.Text(
//                     data.shopAddress!,
//                     style: const pw.TextStyle(fontSize: 9, color: _grey),
//                   ),
//               ],
//             ),
//             pw.SizedBox(width: 8),
//             pw.Container(
//               width: 38,
//               height: 38,
//               decoration: const pw.BoxDecoration(
//                 color: _gold,
//                 shape: pw.BoxShape.circle,
//               ),
//               alignment: pw.Alignment.center,
//               child: pw.Text(
//                 initials,
//                 style: pw.TextStyle(
//                   fontSize: 13,
//                   fontWeight: pw.FontWeight.bold,
//                   color: PdfColors.white,
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ],
//     );
//   }

//   // ── META SECTION ────────────────────────────────────
//   static pw.Widget _metaSection(ReceiptData data) {
//     return pw.Row(
//       crossAxisAlignment: pw.CrossAxisAlignment.start,
//       children: [
//         pw.Expanded(
//           child: pw.Column(
//             crossAxisAlignment: pw.CrossAxisAlignment.start,
//             mainAxisSize: pw.MainAxisSize.min,
//             children: [
//               pw.Text(
//                 'BILL TO',
//                 style: pw.TextStyle(
//                   fontSize: 7,
//                   fontWeight: pw.FontWeight.bold,
//                   color: _gold,
//                   letterSpacing: 1.2,
//                 ),
//               ),
//               pw.SizedBox(height: 5),
//               pw.Text(
//                 data.customerName ?? 'Walk-in Customer',
//                 style: pw.TextStyle(
//                   fontSize: 12,
//                   fontWeight: pw.FontWeight.bold,
//                   color: _dark,
//                 ),
//               ),
//               if (data.customerPhone?.isNotEmpty == true) ...[
//                 pw.SizedBox(height: 3),
//                 pw.Text(
//                   data.customerPhone!,
//                   style: const pw.TextStyle(fontSize: 9, color: _grey),
//                 ),
//               ],
//             ],
//           ),
//         ),
//         pw.Column(
//           crossAxisAlignment: pw.CrossAxisAlignment.end,
//           mainAxisSize: pw.MainAxisSize.min,
//           children: [
//             _metaRow('Invoice ID', '#${data.invoiceNumber ?? "N/A"}'),
//             pw.SizedBox(height: 4),
//             _metaRow('Date', data.date ?? ''),
//             if (data.paymentStatus != null) ...[
//               pw.SizedBox(height: 6),
//               _statusBadge(data.paymentStatus!),
//             ],
//           ],
//         ),
//       ],
//     );
//   }

//   static pw.Widget _metaRow(String label, String value) {
//     return pw.Row(
//       mainAxisSize: pw.MainAxisSize.min,
//       children: [
//         pw.Text(
//           '$label: ',
//           style: const pw.TextStyle(fontSize: 9, color: _grey),
//         ),
//         pw.Text(
//           value,
//           style: pw.TextStyle(
//             fontSize: 9,
//             fontWeight: pw.FontWeight.bold,
//             color: _dark,
//           ),
//         ),
//       ],
//     );
//   }

//   static pw.Widget _statusBadge(String status) {
//     final isPaid = status.toLowerCase() == 'paid';
//     final color = isPaid ? _green : const PdfColor(0.953, 0.612, 0.071);
//     final bg = isPaid
//         ? const PdfColor(0.878, 0.976, 0.914)
//         : const PdfColor(1.0, 0.945, 0.851);
//     return pw.Container(
//       padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
//       decoration: pw.BoxDecoration(
//         color: bg,
//         border: pw.Border.all(color: color, width: 0.7),
//         borderRadius: pw.BorderRadius.circular(4),
//       ),
//       child: pw.Text(
//         status.toUpperCase(),
//         style: pw.TextStyle(
//           fontSize: 8,
//           fontWeight: pw.FontWeight.bold,
//           color: color,
//         ),
//       ),
//     );
//   }

//   // ── TABLE SECTION ───────────────────────────────────
//   static pw.Widget _tableSection(ReceiptData data, String cur) {
//     return pw.Column(
//       crossAxisAlignment: pw.CrossAxisAlignment.stretch,
//       mainAxisSize: pw.MainAxisSize.min,
//       children: [
//         pw.Container(
//           padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
//           color: _goldLight,
//           child: pw.Row(
//             children: [
//               pw.Expanded(flex: 4, child: _th('ITEM')),
//               pw.Expanded(flex: 3, child: _th('DETAILS', right: true)),
//               pw.Expanded(flex: 3, child: _th('AMOUNT', right: true)),
//             ],
//           ),
//         ),
//         pw.Container(height: 1.5, color: _gold),
//         ...data.items.asMap().entries.map(
//           (e) => _itemRow(e.value, cur, e.key.isEven),
//         ),
//       ],
//     );
//   }

//   static pw.Widget _th(String text, {bool right = false}) {
//     return pw.Text(
//       text,
//       style: pw.TextStyle(
//         fontSize: 8,
//         fontWeight: pw.FontWeight.bold,
//         color: _gold,
//         letterSpacing: 0.8,
//       ),
//       textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
//     );
//   }

//   static pw.Widget _itemRow(ReceiptLineItem item, String cur, bool isEven) {
//     return pw.Container(
//       padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
//       color: isEven ? _bgStripe : PdfColors.white,
//       child: pw.Row(
//         children: [
//           pw.Expanded(
//             flex: 4,
//             child: pw.Text(
//               item.name,
//               style: pw.TextStyle(
//                 fontSize: 10,
//                 fontWeight: pw.FontWeight.bold,
//                 color: _dark,
//               ),
//             ),
//           ),
//           pw.Expanded(
//             flex: 3,
//             child: pw.Text(
//               item.detail,
//               style: const pw.TextStyle(fontSize: 9, color: _grey),
//               textAlign: pw.TextAlign.right,
//             ),
//           ),
//           pw.Expanded(
//             flex: 3,
//             child: pw.Text(
//               '$cur ${item.price.toStringAsFixed(0)}',
//               style: pw.TextStyle(
//                 fontSize: 10,
//                 fontWeight: pw.FontWeight.bold,
//                 color: _dark,
//               ),
//               textAlign: pw.TextAlign.right,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── TOTALS ──────────────────────────────────────────
//   // crossAxisAlignment.stretch hataya — woh infinity crash ka asli wajah tha
//   // pw.Container bina width ke stretch mein infinite ho jaata hai
//   static pw.Widget _totalsSection(ReceiptData data, String cur) {
//     return pw.Row(
//       mainAxisAlignment: pw.MainAxisAlignment.end,
//       children: [
//         pw.Column(
//           crossAxisAlignment: pw.CrossAxisAlignment.end,
//           mainAxisSize: pw.MainAxisSize.min,
//           children: [
//             _totalLine('Subtotal', '$cur ${data.subTotal.toStringAsFixed(0)}'),
//             if (data.discount > 0)
//               _totalLine(
//                 'Discount',
//                 '- $cur ${data.discount.toStringAsFixed(0)}',
//                 valueColor: _red,
//               ),
//             pw.SizedBox(height: 5),
//             // Fixed width divider — no stretch
//             pw.SizedBox(
//               width: 200,
//               child: pw.Divider(color: _border, thickness: 0.5),
//             ),
//             pw.SizedBox(height: 3),
//             _totalLine(
//               'Total',
//               '$cur ${data.grandTotal.toStringAsFixed(0)}',
//               bold: true,
//             ),
//             pw.SizedBox(height: 3),
//             _totalLine(
//               'Amount Paid',
//               '$cur ${data.paidAmount.toStringAsFixed(0)}',
//               valueColor: _green,
//             ),
//             if (data.remaining > 0)
//               _totalLine(
//                 'Remaining',
//                 '$cur ${data.remaining.toStringAsFixed(0)}',
//                 valueColor: _red,
//               ),
//           ],
//         ),
//       ],
//     );
//   }

//   static pw.Widget _totalLine(
//     String label,
//     String value, {
//     PdfColor? valueColor,
//     bool bold = false,
//   }) {
//     return pw.Padding(
//       padding: const pw.EdgeInsets.symmetric(vertical: 3),
//       child: pw.Row(
//         mainAxisSize: pw.MainAxisSize.min,
//         children: [
//           pw.SizedBox(
//             width: 85,
//             child: pw.Text(
//               label,
//               style: pw.TextStyle(
//                 fontSize: bold ? 11 : 10,
//                 color: bold ? _dark : _grey,
//                 fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
//               ),
//             ),
//           ),
//           pw.SizedBox(width: 12),
//           pw.SizedBox(
//             width: 100,
//             child: pw.Text(
//               value,
//               style: pw.TextStyle(
//                 fontSize: bold ? 11 : 10,
//                 fontWeight: pw.FontWeight.bold,
//                 color: valueColor ?? _dark,
//               ),
//               textAlign: pw.TextAlign.right,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── BALANCE BAR ─────────────────────────────────────
//   static pw.Widget _balanceBar(ReceiptData data, String cur) {
//     return pw.Container(
//       padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 13),
//       color: _gold,
//       child: pw.Row(
//         mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//         children: [
//           pw.Text(
//             'Balance Due',
//             style: pw.TextStyle(
//               fontSize: 12,
//               fontWeight: pw.FontWeight.bold,
//               color: PdfColors.white,
//             ),
//           ),
//           pw.Text(
//             '$cur ${data.remaining.toStringAsFixed(0)}',
//             style: pw.TextStyle(
//               fontSize: 16,
//               fontWeight: pw.FontWeight.bold,
//               color: PdfColors.white,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── FOOTER ──────────────────────────────────────────
//   static pw.Widget _footer(ReceiptData data) {
//     return pw.Text(
//       'Thank you for your business  ${data.shopName ?? "Gold System"}',
//       style: const pw.TextStyle(fontSize: 9, color: _grey),
//       textAlign: pw.TextAlign.center,
//     );
//   }
// }

import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/receipt_data.dart';

class ReceiptPdfService {
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _border = PdfColor(0.878, 0.878, 0.878);
  static const _bgStripe = PdfColor(0.969, 0.969, 0.969);
  static const _green = PdfColor(0.180, 0.800, 0.443);
  static const _red = PdfColor(0.906, 0.298, 0.235);

  /// ✅ NEW: Get page format based on printer type
  static PdfPageFormat getPageFormat(String printerType) {
    switch (printerType) {
      case '58mm':
        return PdfPageFormat(
          58 * PdfPageFormat.mm,
          1000,
          marginLeft: 2,
          marginRight: 2,
          marginTop: 5,
          marginBottom: 5,
        );
      case '80mm':
        return PdfPageFormat(
          80 * PdfPageFormat.mm,
          1000,
          marginLeft: 3,
          marginRight: 3,
          marginTop: 5,
          marginBottom: 5,
        );
      case 'A4':
      default:
        return PdfPageFormat.a4;
    }
  }

  /// ✅ NEW: Generate PDF with printer type
  static Future<Uint8List> generateWithPrinterType(
    ReceiptData data, {
    required String printerType,
  }) async {
    final pdf = pw.Document();
    final cur = data.currency ?? 'Rs';
    final pageFormat = getPageFormat(printerType);
    final isThermal = printerType != 'A4';
    final fontSize = isThermal ? 8.0 : 10.0;

    final ttf = await PdfGoogleFonts.poppinsRegular();
    final ttfBold = await PdfGoogleFonts.poppinsSemiBold();

    // Pre-load the uploaded shop-logo bytes so the synchronous build can
    // embed it directly. Falls back to the gold "A" wordmark if missing.
    pw.MemoryImage? logoImage;
    if (data.showShopLogo && (data.shopLogoPath ?? '').isNotEmpty) {
      try {
        final f = File(data.shopLogoPath!);
        if (await f.exists()) {
          logoImage = pw.MemoryImage(await f.readAsBytes());
        }
      } catch (_) {
        // ignore — fall back to the wordmark
      }
    }

    if (isThermal) {
      // Thermal printer format (58mm / 80mm)
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
          build: (_) => _buildThermalLayout(data, cur, fontSize),
        ),
      );
    } else {
      // A4 printer format
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 28),
          theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
          build: (_) => _buildA4Layout(data, cur, logoImage),
        ),
      );
    }

    return pdf.save();
  }

  /// Premium A4 receipt layout (Modern Atelier). Uses the new
  /// [ReceiptData] fields (headerNote / footerMessage / terms / tax /
  /// showShopLogo) coming from the Receipt tab in Shop Settings.
  static pw.Widget _buildA4Layout(
    ReceiptData data,
    String cur, [
    pw.MemoryImage? logoImage,
  ]) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        _a4Header(data, logoImage),
        pw.SizedBox(height: 18),
        _a4MetaBar(data),
        pw.SizedBox(height: 18),
        _a4ItemsTable(data, cur),
        pw.SizedBox(height: 14),
        _a4Totals(data, cur),
        pw.SizedBox(height: 18),
        _a4BalanceBar(data, cur),
        pw.SizedBox(height: 22),
        _a4Footer(data),
      ],
    );
  }

  // ── A4: Header (logo + shop info on left, invoice block on right) ──
  static pw.Widget _a4Header(ReceiptData data, [pw.MemoryImage? logoImage]) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (data.showShopLogo) ...[
                if (logoImage != null)
                  pw.Container(
                    width: 48,
                    height: 48,
                    decoration: pw.BoxDecoration(
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: _border, width: 0.5),
                    ),
                    child: pw.ClipRRect(
                      horizontalRadius: 6,
                      verticalRadius: 6,
                      child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                    ),
                  )
                else
                  pw.Container(
                    width: 42,
                    height: 42,
                    decoration: pw.BoxDecoration(
                      color: _gold,
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      'A',
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                pw.SizedBox(width: 12),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      (data.shopName ?? 'Assan Jewel').toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: _dark,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if ((data.headerNote ?? '').isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          data.headerNote!,
                          style: pw.TextStyle(
                            fontSize: 9,
                            color: _gold,
                            fontStyle: pw.FontStyle.italic,
                          ),
                        ),
                      ),
                    if ((data.shopAddress ?? '').isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Text(
                          data.shopAddress!,
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: _grey,
                          ),
                        ),
                      ),
                    if ((data.shopPhone ?? '').isNotEmpty)
                      pw.Text(
                        data.shopPhone!,
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: _grey,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          decoration: pw.BoxDecoration(
            color: _goldLight,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: _gold, width: 0.6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                data.receiptTitle.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: _gold,
                  letterSpacing: 1.4,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                data.invoiceNumber ?? '—',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
              pw.SizedBox(height: 4),
              if ((data.date ?? '').isNotEmpty)
                pw.Text(
                  data.date!,
                  style: const pw.TextStyle(fontSize: 9, color: _grey),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── A4: Meta bar (BILL TO + payment status) ────────────────────────
  static pw.Widget _a4MetaBar(ReceiptData data) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'BILL TO',
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _gold,
                    letterSpacing: 1.6,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  data.customerName?.isNotEmpty == true
                      ? data.customerName!
                      : 'Walk-in customer',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: _dark,
                  ),
                ),
                if ((data.customerPhone ?? '').isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    data.customerPhone!,
                    style: const pw.TextStyle(fontSize: 9, color: _grey),
                  ),
                ],
              ],
            ),
          ),
          if ((data.paymentStatus ?? '').isNotEmpty)
            _a4StatusBadge(data.paymentStatus!),
        ],
      ),
    );
  }

  static pw.Widget _a4StatusBadge(String status) {
    final lower = status.toLowerCase();
    final PdfColor bg;
    final PdfColor fg;
    if (lower == 'paid') {
      bg = const PdfColor(0.847, 0.945, 0.890);
      fg = const PdfColor(0.118, 0.561, 0.369);
    } else if (lower == 'partial' || lower == 'partially paid') {
      bg = const PdfColor(0.984, 0.929, 0.835);
      fg = const PdfColor(0.725, 0.486, 0.122);
    } else {
      bg = const PdfColor(0.961, 0.867, 0.851);
      fg = const PdfColor(0.698, 0.227, 0.184);
    }
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(999),
      ),
      child: pw.Text(
        status.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: fg,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  // ── A4: Items table ────────────────────────────────────────────────
  static pw.Widget _a4ItemsTable(ReceiptData data, String cur) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        children: [
          // Header
          pw.Container(
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const pw.BoxDecoration(
              color: _goldLight,
              borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(6),
                topRight: pw.Radius.circular(6),
              ),
            ),
            child: pw.Row(
              children: [
                pw.SizedBox(
                  width: 26,
                  child: _a4Th('#'),
                ),
                pw.Expanded(flex: 4, child: _a4Th('ITEM')),
                pw.Expanded(flex: 3, child: _a4Th('DETAILS')),
                pw.Expanded(
                  flex: 2,
                  child: _a4Th('AMOUNT', right: true),
                ),
              ],
            ),
          ),
          // Rows
          for (var i = 0; i < data.items.length; i++)
            _a4ItemRow(i + 1, data.items[i], cur, isEven: i.isEven),
        ],
      ),
    );
  }

  static pw.Widget _a4Th(String text, {bool right = false}) {
    return pw.Text(
      text,
      textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
        color: _gold,
        letterSpacing: 1.0,
      ),
    );
  }

  static pw.Widget _a4ItemRow(
    int index,
    ReceiptLineItem item,
    String cur, {
    required bool isEven,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: pw.BoxDecoration(
        color: isEven ? PdfColors.white : _bgStripe,
        border: const pw.Border(
          top: pw.BorderSide(color: _border, width: 0.4),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: 26,
            child: pw.Text(
              '$index',
              style: const pw.TextStyle(fontSize: 9, color: _grey),
            ),
          ),
          pw.Expanded(
            flex: 4,
            child: pw.Text(
              item.name,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              item.detail,
              style: const pw.TextStyle(fontSize: 9, color: _grey),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              '$cur ${_money(item.price)}',
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── A4: Totals block ──────────────────────────────────────────────
  static pw.Widget _a4Totals(ReceiptData data, String cur) {
    return pw.Row(
      children: [
        pw.Spacer(flex: 3),
        pw.Expanded(
          flex: 4,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _a4TotalLine('Subtotal', '$cur ${_money(data.subTotal)}'),
              if (data.discount > 0)
                _a4TotalLine(
                  'Discount',
                  '- $cur ${_money(data.discount)}',
                  emphasis: false,
                ),
              if (data.taxAmount > 0 && (data.taxLabel ?? '').isNotEmpty)
                _a4TotalLine(
                  '${data.taxLabel}'
                  '${data.taxRate != null ? " (${data.taxRate!.toStringAsFixed(data.taxRate! % 1 == 0 ? 0 : 2)}%)" : ""}',
                  '$cur ${_money(data.taxAmount)}',
                ),
              pw.SizedBox(height: 4),
              pw.Container(
                height: 1,
                color: _border,
              ),
              pw.SizedBox(height: 8),
              _a4TotalLine(
                'GRAND TOTAL',
                '$cur ${_money(data.grandTotal)}',
                emphasis: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _a4TotalLine(
    String label,
    String value, {
    bool emphasis = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: emphasis ? 12 : 10,
                fontWeight:
                    emphasis ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: emphasis ? _dark : _grey,
                letterSpacing: emphasis ? 0.8 : 0,
              ),
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: emphasis ? 13 : 10,
              fontWeight: pw.FontWeight.bold,
              color: emphasis ? _gold : _dark,
            ),
          ),
        ],
      ),
    );
  }

  // ── A4: Balance bar (Paid / Remaining / Total) ────────────────────
  static pw.Widget _a4BalanceBar(ReceiptData data, String cur) {
    return pw.Container(
      padding:
          const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: pw.BoxDecoration(
        color: _dark,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        children: [
          _a4BalanceCell(
            'PAID',
            '$cur ${_money(data.paidAmount)}',
            _green,
          ),
          _a4BalanceDivider(),
          _a4BalanceCell(
            'REMAINING',
            '$cur ${_money(data.remaining)}',
            data.remaining > 0 ? _red : _green,
          ),
          _a4BalanceDivider(),
          _a4BalanceCell(
            'TOTAL',
            '$cur ${_money(data.grandTotal)}',
            _gold,
          ),
        ],
      ),
    );
  }

  static pw.Widget _a4BalanceCell(String label, String value, PdfColor accent) {
    return pw.Expanded(
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey400,
              letterSpacing: 1.4,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _a4BalanceDivider() {
    return pw.Container(
      width: 1,
      height: 32,
      margin: const pw.EdgeInsets.symmetric(horizontal: 12),
      color: PdfColors.grey700,
    );
  }

  // ── A4: Footer (message + terms + powered-by) ─────────────────────
  static pw.Widget _a4Footer(ReceiptData data) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        if ((data.footerMessage ?? '').isNotEmpty) ...[
          pw.Center(
            child: pw.Text(
              data.footerMessage!,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: _gold,
                fontStyle: pw.FontStyle.italic,
              ),
            ),
          ),
          pw.SizedBox(height: 10),
        ],
        if ((data.terms ?? '').isNotEmpty) ...[
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: pw.BoxDecoration(
              color: _bgStripe,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              data.terms!,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: _grey,
                lineSpacing: 2.0,
              ),
            ),
          ),
          pw.SizedBox(height: 8),
        ],
        if ((data.notes ?? '').isNotEmpty) ...[
          pw.Center(
            child: pw.Text(
              data.notes!,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 8, color: _grey),
            ),
          ),
          pw.SizedBox(height: 6),
        ],
        pw.Center(
          child: pw.Text(
            'Generated by Assan Jewel · Powered by GOFTECH',
            style: pw.TextStyle(
              fontSize: 7,
              color: PdfColors.grey400,
              letterSpacing: 1.0,
            ),
          ),
        ),
      ],
    );
  }

  static String _money(double v) {
    final s = v.toStringAsFixed(0);
    // Insert comma thousands separators.
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  /// ✅ NEW: Thermal printer layout (58mm / 80mm)
  static pw.Widget _buildThermalLayout(
    ReceiptData data,
    String cur,
    double fontSize,
  ) {
    final raw = (data.shopName ?? 'GS').trim().split(RegExp(r'\s+'));
    final initials = raw
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();

    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          /// SHOP NAME
          pw.Text(
            data.shopName ?? 'Gold System',
            style: pw.TextStyle(
              fontSize: fontSize + 2,
              fontWeight: pw.FontWeight.bold,
              color: _dark,
            ),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 4),

          /// CONTACT
          if (data.shopPhone?.isNotEmpty == true)
            pw.Text(
              data.shopPhone!,
              style: pw.TextStyle(fontSize: fontSize - 1, color: _grey),
              textAlign: pw.TextAlign.center,
            ),

          pw.SizedBox(height: 8),
          pw.Container(height: 1, color: _border),
          pw.SizedBox(height: 8),

          /// INVOICE & DATE
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Invoice #${data.invoiceNumber ?? "N/A"}',
                style: pw.TextStyle(
                  fontSize: fontSize,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
              pw.Text(
                data.date ?? '',
                style: pw.TextStyle(fontSize: fontSize - 1, color: _grey),
              ),
            ],
          ),

          pw.SizedBox(height: 8),

          /// CUSTOMER
          pw.Text(
            data.customerName ?? 'Walk-in Customer',
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
              color: _dark,
            ),
            textAlign: pw.TextAlign.center,
          ),

          pw.SizedBox(height: 8),
          pw.Container(height: 1, color: _border),
          pw.SizedBox(height: 8),

          /// ITEMS
          ...data.items.map(
            (item) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    item.name,
                    style: pw.TextStyle(
                      fontSize: fontSize,
                      fontWeight: pw.FontWeight.bold,
                      color: _dark,
                    ),
                  ),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        item.detail,
                        style: pw.TextStyle(
                          fontSize: fontSize - 1,
                          color: _grey,
                        ),
                      ),
                      pw.Text(
                        '$cur ${item.price.toStringAsFixed(0)}',
                        style: pw.TextStyle(
                          fontSize: fontSize,
                          fontWeight: pw.FontWeight.bold,
                          color: _dark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          pw.SizedBox(height: 8),
          pw.Container(height: 1, color: _border),
          pw.SizedBox(height: 8),

          /// TOTALS
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Subtotal',
                style: pw.TextStyle(fontSize: fontSize, color: _grey),
              ),
              pw.Text(
                '$cur ${data.subTotal.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: fontSize,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
            ],
          ),

          if (data.discount > 0) ...[
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Discount',
                  style: pw.TextStyle(fontSize: fontSize, color: _grey),
                ),
                pw.Text(
                  '- $cur ${data.discount.toStringAsFixed(0)}',
                  style: pw.TextStyle(
                    fontSize: fontSize,
                    fontWeight: pw.FontWeight.bold,
                    color: _red,
                  ),
                ),
              ],
            ),
          ],

          pw.SizedBox(height: 6),
          pw.Container(height: 1, color: _border),
          pw.SizedBox(height: 6),

          /// GRAND TOTAL
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'TOTAL',
                style: pw.TextStyle(
                  fontSize: fontSize + 1,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
              pw.Text(
                '$cur ${data.grandTotal.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: fontSize + 2,
                  fontWeight: pw.FontWeight.bold,
                  color: _gold,
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 6),

          /// PAYMENT INFO
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Paid',
                style: pw.TextStyle(fontSize: fontSize, color: _grey),
              ),
              pw.Text(
                '$cur ${data.paidAmount.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: fontSize,
                  fontWeight: pw.FontWeight.bold,
                  color: _green,
                ),
              ),
            ],
          ),

          if (data.remaining > 0) ...[
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Remaining',
                  style: pw.TextStyle(fontSize: fontSize, color: _grey),
                ),
                pw.Text(
                  '$cur ${data.remaining.toStringAsFixed(0)}',
                  style: pw.TextStyle(
                    fontSize: fontSize,
                    fontWeight: pw.FontWeight.bold,
                    color: _red,
                  ),
                ),
              ],
            ),
          ],

          pw.SizedBox(height: 12),
          pw.Container(height: 1, color: _border),
          pw.SizedBox(height: 8),

          /// THANK YOU
          pw.Text(
            'Thank you for your business!',
            style: pw.TextStyle(fontSize: fontSize - 1, color: _grey),
            textAlign: pw.TextAlign.center,
          ),

          pw.SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── Legacy A4 helpers (kept for now; the new _a4* helpers above
  //    replace them but these stay in place in case downstream callers
  //    reflect on them — analyzer warnings silenced per-method below).
  // ignore: unused_element
  static pw.Widget _topSection(ReceiptData data) {
    final raw = (data.shopName ?? 'GS').trim().split(RegExp(r'\s+'));
    final initials = raw
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          'Invoice',
          style: pw.TextStyle(
            fontSize: 24,
            fontWeight: pw.FontWeight.bold,
            color: _dark,
          ),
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

  // ── META SECTION ────────────────────────────────────
  // ignore: unused_element
  static pw.Widget _metaSection(ReceiptData data) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                'BILL TO',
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
            _metaRow('Invoice ID', '#${data.invoiceNumber ?? "N/A"}'),
            pw.SizedBox(height: 4),
            _metaRow('Date', data.date ?? ''),
            if (data.paymentStatus != null) ...[
              pw.SizedBox(height: 6),
              _statusBadge(data.paymentStatus!),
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
    final isPaid = status.toLowerCase() == 'paid';
    final color = isPaid ? _green : const PdfColor(0.953, 0.612, 0.071);
    final bg = isPaid
        ? const PdfColor(0.878, 0.976, 0.914)
        : const PdfColor(1.0, 0.945, 0.851);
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

  // ── TABLE SECTION ───────────────────────────────────
  // ignore: unused_element
  static pw.Widget _tableSection(ReceiptData data, String cur) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          color: _goldLight,
          child: pw.Row(
            children: [
              pw.Expanded(flex: 4, child: _th('ITEM')),
              pw.Expanded(flex: 3, child: _th('DETAILS', right: true)),
              pw.Expanded(flex: 3, child: _th('AMOUNT', right: true)),
            ],
          ),
        ),
        pw.Container(height: 1.5, color: _gold),
        ...data.items.asMap().entries.map(
          (e) => _itemRow(e.value, cur, e.key.isEven),
        ),
      ],
    );
  }

  static pw.Widget _th(String text, {bool right = false}) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
        color: _gold,
        letterSpacing: 0.8,
      ),
      textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
    );
  }

  static pw.Widget _itemRow(ReceiptLineItem item, String cur, bool isEven) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      color: isEven ? _bgStripe : PdfColors.white,
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 4,
            child: pw.Text(
              item.name,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              item.detail,
              style: const pw.TextStyle(fontSize: 9, color: _grey),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              '$cur ${item.price.toStringAsFixed(0)}',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  // ── TOTALS ──────────────────────────────────────────
  // ignore: unused_element
  static pw.Widget _totalsSection(ReceiptData data, String cur) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _totalLine('Subtotal', '$cur ${data.subTotal.toStringAsFixed(0)}'),
            if (data.discount > 0)
              _totalLine(
                'Discount',
                '- $cur ${data.discount.toStringAsFixed(0)}',
                valueColor: _red,
              ),
            pw.SizedBox(height: 5),
            pw.SizedBox(
              width: 200,
              child: pw.Divider(color: _border, thickness: 0.5),
            ),
            pw.SizedBox(height: 3),
            _totalLine(
              'Total',
              '$cur ${data.grandTotal.toStringAsFixed(0)}',
              bold: true,
            ),
            pw.SizedBox(height: 3),
            _totalLine(
              'Amount Paid',
              '$cur ${data.paidAmount.toStringAsFixed(0)}',
              valueColor: _green,
            ),
            if (data.remaining > 0)
              _totalLine(
                'Remaining',
                '$cur ${data.remaining.toStringAsFixed(0)}',
                valueColor: _red,
              ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _totalLine(
    String label,
    String value, {
    PdfColor? valueColor,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.SizedBox(
            width: 85,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: bold ? 11 : 10,
                color: bold ? _dark : _grey,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.SizedBox(width: 12),
          pw.SizedBox(
            width: 100,
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: bold ? 11 : 10,
                fontWeight: pw.FontWeight.bold,
                color: valueColor ?? _dark,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  // ── BALANCE BAR ─────────────────────────────────────
  // ignore: unused_element
  static pw.Widget _balanceBar(ReceiptData data, String cur) {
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
            '$cur ${data.remaining.toStringAsFixed(0)}',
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
  // ignore: unused_element
  static pw.Widget _footer(ReceiptData data) {
    return pw.Text(
      'Thank you for your business  ${data.shopName ?? "Gold System"}',
      style: const pw.TextStyle(fontSize: 9, color: _grey),
      textAlign: pw.TextAlign.center,
    );
  }

  /// ✅ NEW: Download PDF to file
  static Future<String?> downloadReceiptPdf(
    String fileName,
    Uint8List pdfBytes,
  ) async {
    try {
      Directory? directory;

      if (Platform.isWindows) {
        final userProfile = Platform.environment['USERPROFILE'];
        if (userProfile != null) {
          directory = Directory('$userProfile\\Downloads');
          if (!await directory.exists()) {
            await directory.create(recursive: true);
          }
        }
        directory ??= await getDownloadsDirectory();
      } else if (Platform.isMacOS) {
        directory = await getApplicationDocumentsDirectory();
      } else if (Platform.isLinux) {
        directory = await getDownloadsDirectory();
      } else if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) return null;

      String cleanName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final finalFileName = cleanName.endsWith('.pdf')
          ? '${cleanName.replaceAll('.pdf', '')}_$timestamp.pdf'
          : '${cleanName}_$timestamp.pdf';

      final filePath =
          '${directory.path}${Platform.pathSeparator}$finalFileName';
      final file = File(filePath);

      await file.writeAsBytes(pdfBytes);
      debugPrint("✅ PDF Saved to: $filePath");
      return filePath;
    } catch (e) {
      debugPrint("❌ Error saving PDF: $e");
      return null;
    }
  }

  /// ✅ NEW: Print PDF to selected printer
  static Future<bool> printReceiptPdf(Uint8List pdfBytes) async {
    try {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdfBytes,
      );
      return true;
    } catch (e) {
      debugPrint("❌ Print error: $e");
      return false;
    }
  }
}
