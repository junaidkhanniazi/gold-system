import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/gold_calc.dart';
import '../models/receipt_data.dart';

/// Renders a [ReceiptData] to PDF in the shop's chosen paper size.
///
/// Three formats are supported and each has a purpose-built layout rather
/// than one layout squeezed into three widths:
///
/// * **A4** — a full invoice on `pw.MultiPage`, so a sale with thirty
///   lines paginates with a repeated table header and page numbers
///   instead of running off the bottom of a single fixed page.
/// * **80 mm / 58 mm** — continuous receipt rolls. The page height is
///   `double.infinity`, so the paper is cut to the content instead of
///   ejecting a metre of blank roll.
///
/// Sale receipts print the full metal breakdown per line (purity, net,
/// polish/wastage, total weight, rate, making charge, amount) plus the
/// day's 24K and applied rates. Receipts for other transaction types
/// (repair, exchange, custom order) carry no breakdown and collapse to a
/// simple name/detail/amount table.
class ReceiptPdfService {
  // ── Palette ───────────────────────────────────────────────────────
  static const _gold = PdfColor(0.776, 0.655, 0.412);
  static const _goldLight = PdfColor(0.980, 0.957, 0.910);
  static const _dark = PdfColor(0.118, 0.118, 0.118);
  static const _grey = PdfColor(0.467, 0.467, 0.467);
  static const _border = PdfColor(0.878, 0.878, 0.878);
  static const _bgStripe = PdfColor(0.973, 0.973, 0.973);
  static const _green = PdfColor(0.106, 0.514, 0.322);
  static const _red = PdfColor(0.698, 0.227, 0.184);

  /// Paper sizes the UI offers.
  static const List<String> formats = ['A4', '80mm', '58mm'];

  static const Map<String, String> formatLabels = {
    'A4': 'A4 sheet',
    '80mm': '80 mm roll',
    '58mm': '58 mm roll',
  };

  /// Normalises anything stored/passed in to a supported format name.
  static String normalizeFormat(String? value) =>
      formats.contains(value) ? value! : 'A4';

  /// Page geometry for [printerType].
  ///
  /// The roll formats use an infinite height so the page grows with the
  /// content; margins are part of the format (rather than the page) so
  /// `Printing.layoutPdf` reports the right printable area to the driver.
  static PdfPageFormat getPageFormat(String printerType) {
    switch (normalizeFormat(printerType)) {
      case '58mm':
        return const PdfPageFormat(
          58 * PdfPageFormat.mm,
          double.infinity,
          marginAll: 3 * PdfPageFormat.mm,
        );
      case '80mm':
        return const PdfPageFormat(
          80 * PdfPageFormat.mm,
          double.infinity,
          marginAll: 4 * PdfPageFormat.mm,
        );
      case 'A4':
      default:
        return PdfPageFormat.a4;
    }
  }

  // ── Fonts ─────────────────────────────────────────────────────────

  /// Cached so a multi-page invoice does not re-fetch the face per page.
  static pw.ThemeData? _cachedTheme;

  /// Poppins from Google Fonts when it can be fetched, the PDF core
  /// Helvetica otherwise.
  ///
  /// `PdfGoogleFonts` downloads on first use. On an offline-first desktop
  /// install that throws, which previously took the whole receipt down —
  /// the shop could not print at all without internet. Falling back keeps
  /// printing working; the layout is metric-compatible either way.
  static Future<pw.ThemeData> _theme() async {
    if (_cachedTheme != null) return _cachedTheme!;
    try {
      _cachedTheme = pw.ThemeData.withFont(
        base: await PdfGoogleFonts.poppinsRegular(),
        bold: await PdfGoogleFonts.poppinsSemiBold(),
      );
    } catch (e) {
      debugPrint('⚠️ Receipt font download failed, using Helvetica: $e');
      _cachedTheme = pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      );
    }
    return _cachedTheme!;
  }

  // ── Entry point ───────────────────────────────────────────────────

  static Future<Uint8List> generateWithPrinterType(
    ReceiptData data, {
    required String printerType,
  }) async {
    final format = normalizeFormat(printerType);
    final pdf = pw.Document();
    final cur = data.currency ?? 'Rs';
    final theme = await _theme();
    final logo = await _loadLogo(data);

    if (format == 'A4') {
      pdf.addPage(_a4Page(data, cur, theme, logo));
    } else {
      pdf.addPage(_rollPage(data, cur, theme, logo, format));
    }

    return pdf.save();
  }

  /// Pre-loads the uploaded shop logo so the synchronous page builders can
  /// embed it. Missing/unreadable files silently fall back to the wordmark.
  static Future<pw.MemoryImage?> _loadLogo(ReceiptData data) async {
    if (!data.showShopLogo) return null;
    final path = data.shopLogoPath ?? '';
    if (path.isEmpty) return null;
    try {
      final f = File(path);
      if (!await f.exists()) return null;
      return pw.MemoryImage(await f.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  // ══════════════════════════════════════════════════════════════════
  //  A4
  // ══════════════════════════════════════════════════════════════════

  static pw.Page _a4Page(
    ReceiptData data,
    String cur,
    pw.ThemeData theme,
    pw.MemoryImage? logo,
  ) {
    final detailed = data.hasMetalBreakdown;

    return pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      // Generous, symmetric margins. The old layout used 28pt all round
      // on a fixed page, which left the totals crowding the paper edge on
      // anything longer than a few lines.
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 46),
      header: (ctx) => ctx.pageNumber == 1
          ? _a4Header(data, logo)
          : _a4ContinuationHeader(data),
      footer: (ctx) => _a4PageFooter(ctx),
      build: (ctx) => [
        pw.SizedBox(height: 16),
        _a4MetaBar(data),
        pw.SizedBox(height: 16),
        _itemsTable(data, cur, detailed: detailed),
        pw.SizedBox(height: 14),
        // Wrap is not splittable inside a MultiPage, so the money blocks
        // move to the next page as one unit rather than being torn in
        // half — a totals column orphaned from its grand total is the
        // ugliest thing a long invoice can do.
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _a4Totals(data, cur),
                pw.SizedBox(height: 16),
                _a4BalanceBar(data, cur),
                if (data.hasRateInfo) ...[
                  pw.SizedBox(height: 12),
                  _rateStrip(data, cur),
                ],
                pw.SizedBox(height: 18),
                _a4Footer(data),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _a4Header(ReceiptData data, pw.MemoryImage? logo) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (data.showShopLogo) ...[
                    _logoMark(logo, 46),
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
                            letterSpacing: 0.6,
                          ),
                        ),
                        if ((data.headerNote ?? '').isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 3),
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
                                lineSpacing: 1.5,
                              ),
                            ),
                          ),
                        if ((data.shopPhone ?? '').isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 2),
                            child: pw.Text(
                              'Phone: ${data.shopPhone!}',
                              style: const pw.TextStyle(
                                fontSize: 8.5,
                                color: _grey,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: _gold,
                      letterSpacing: 1.6,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    data.invoiceNumber ?? '-',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: _dark,
                    ),
                  ),
                  if ((data.date ?? '').isNotEmpty) ...[
                    pw.SizedBox(height: 3),
                    pw.Text(
                      data.date!,
                      style: const pw.TextStyle(fontSize: 8.5, color: _grey),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Container(height: 2, color: _gold),
      ],
    );
  }

  /// Compact strip repeated on pages 2+ so a continuation sheet is still
  /// identifiable on its own.
  static pw.Widget _a4ContinuationHeader(ReceiptData data) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              (data.shopName ?? 'Assan Jewel').toUpperCase(),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
                letterSpacing: 0.6,
              ),
            ),
            pw.Text(
              '${data.receiptTitle.toUpperCase()} ${data.invoiceNumber ?? ""}'
                  .trim(),
              style: const pw.TextStyle(fontSize: 9, color: _grey),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 1, color: _border),
      ],
    );
  }

  static pw.Widget _a4PageFooter(pw.Context ctx) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Text(
        'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
        style: const pw.TextStyle(fontSize: 8, color: _grey),
      ),
    );
  }

  static pw.Widget _logoMark(pw.MemoryImage? logo, double size) {
    if (logo != null) {
      return pw.Container(
        width: size,
        height: size,
        decoration: pw.BoxDecoration(
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: _border, width: 0.5),
        ),
        child: pw.ClipRRect(
          horizontalRadius: 6,
          verticalRadius: 6,
          child: pw.Image(logo, fit: pw.BoxFit.cover),
        ),
      );
    }
    return pw.Container(
      width: size * 0.9,
      height: size * 0.9,
      decoration: pw.BoxDecoration(
        color: _gold,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      alignment: pw.Alignment.center,
      child: pw.Text(
        'A',
        style: pw.TextStyle(
          fontSize: size * 0.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  static pw.Widget _a4MetaBar(ReceiptData data) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                _sectionLabel('BILL TO'),
                pw.SizedBox(height: 5),
                pw.Text(
                  (data.customerName ?? '').isNotEmpty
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
            _statusBadge(data.paymentStatus!),
        ],
      ),
    );
  }

  static pw.Widget _sectionLabel(String text) => pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: _gold,
          letterSpacing: 1.6,
        ),
      );

  static pw.Widget _statusBadge(String status) {
    final lower = status.toLowerCase();
    final PdfColor bg;
    final PdfColor fg;
    if (lower == 'paid') {
      bg = const PdfColor(0.847, 0.945, 0.890);
      fg = _green;
    } else if (lower == 'partial' || lower == 'partially paid') {
      bg = const PdfColor(0.984, 0.929, 0.835);
      fg = const PdfColor(0.725, 0.486, 0.122);
    } else {
      bg = const PdfColor(0.961, 0.867, 0.851);
      fg = _red;
    }
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: pw.BoxDecoration(
        color: bg,
        // The pdf package draws page-sized arcs for a radius far larger than
        // the box (999 flooded the invoice header green); keep it ~half the
        // badge height.
        borderRadius: pw.BorderRadius.circular(9),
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

  // ── A4 items table ────────────────────────────────────────────────

  /// Real `pw.Table` (not stacked Rows) so column widths are consistent
  /// down the page and rows split cleanly across page breaks.
  static pw.Widget _itemsTable(
    ReceiptData data,
    String cur, {
    required bool detailed,
  }) {
    final headers = detailed
        ? const [
            '#',
            'ITEM',
            'PURITY',
            'NET (g)',
            'POLISH (g)',
            'TOTAL (g)',
            'RATE',
            'MAKING',
            'AMOUNT',
          ]
        : const ['#', 'ITEM', 'DETAILS', 'AMOUNT'];

    final widths = detailed
        ? <int, pw.TableColumnWidth>{
            0: const pw.FixedColumnWidth(18),
            1: const pw.FlexColumnWidth(2.4),
            // Wide enough that "PURITY" is not broken mid-word.
            2: const pw.FixedColumnWidth(46),
            3: const pw.FlexColumnWidth(1.1),
            4: const pw.FlexColumnWidth(1.2),
            5: const pw.FlexColumnWidth(1.1),
            6: const pw.FlexColumnWidth(1.3),
            7: const pw.FlexColumnWidth(1.3),
            8: const pw.FlexColumnWidth(1.6),
          }
        : <int, pw.TableColumnWidth>{
            0: const pw.FixedColumnWidth(18),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(3),
            3: const pw.FlexColumnWidth(2),
          };

    // Right-align every numeric column so the decimal points line up.
    final rightFrom = detailed ? 3 : 3;

    return pw.Table(
      columnWidths: widths,
      border: pw.TableBorder.symmetric(
        outside: const pw.BorderSide(color: _border, width: 0.6),
        inside: const pw.BorderSide(color: _border, width: 0.4),
      ),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _goldLight),
          repeat: true,
          children: [
            for (var c = 0; c < headers.length; c++)
              _cell(
                headers[c],
                right: c >= rightFrom,
                bold: true,
                size: 7.5,
                color: _gold,
                letterSpacing: 0.3,
              ),
          ],
        ),
        for (var i = 0; i < data.items.length; i++)
          pw.TableRow(
            decoration: i.isOdd
                ? const pw.BoxDecoration(color: _bgStripe)
                : null,
            children: detailed
                ? _detailedCells(i, data.items[i], cur)
                : _simpleCells(i, data.items[i], cur),
          ),
      ],
    );
  }

  static List<pw.Widget> _detailedCells(
    int index,
    ReceiptLineItem item,
    String cur,
  ) {
    return [
      _cell('${index + 1}', color: _grey),
      _cell(
        item.quantity > 1 ? '${item.name}  x${item.quantity}' : item.name,
        bold: true,
        size: 9,
      ),
      _cell(
        item.purity == null ? '-' : GoldCalc.purityLabel(item.purity),
        size: 8,
      ),
      _cell(_weight(item.netWeight), right: true),
      _cell(_weight(item.wastageGrams), right: true),
      _cell(_weight(item.totalWeight), right: true, bold: true),
      _cell(
        (item.ratePerGram ?? 0) > 0 ? _money(item.ratePerGram!) : '-',
        right: true,
      ),
      _cell(_money(item.makingCharge ?? 0), right: true),
      _cell('$cur ${_money(item.price)}', right: true, bold: true, size: 9),
    ];
  }

  static List<pw.Widget> _simpleCells(
    int index,
    ReceiptLineItem item,
    String cur,
  ) {
    return [
      _cell('${index + 1}', color: _grey),
      _cell(item.name, bold: true, size: 9),
      _cell(item.detail, color: _grey),
      _cell('$cur ${_money(item.price)}', right: true, bold: true, size: 9),
    ];
  }

  static pw.Widget _cell(
    String text, {
    bool right = false,
    bool bold = false,
    double size = 8.5,
    PdfColor color = _dark,
    double letterSpacing = 0,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: size,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
          letterSpacing: letterSpacing,
        ),
      ),
    );
  }

  // ── A4 totals / balance / rates ───────────────────────────────────

  static pw.Widget _a4Totals(ReceiptData data, String cur) {
    final stoneTotal = data.items.fold<double>(
      0,
      (acc, i) => acc + (i.stonePrice ?? 0),
    );
    final makingTotal = data.items.fold<double>(
      0,
      (acc, i) => acc + (i.makingCharge ?? 0),
    );
    final metalTotal = data.items.fold<double>(
      0,
      (acc, i) => acc + (i.goldValue ?? 0),
    );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          flex: 4,
          child: (data.notes ?? '').isEmpty
              ? pw.SizedBox()
              : pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _bgStripe,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('NOTES'),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        data.notes!,
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: _grey,
                          lineSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        pw.SizedBox(width: 18),
        pw.Expanded(
          flex: 5,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (metalTotal > 0)
                _totalLine('Metal value', '$cur ${_money(metalTotal)}'),
              if (makingTotal > 0)
                _totalLine('Making charges', '$cur ${_money(makingTotal)}'),
              if (stoneTotal > 0)
                _totalLine('Stone charges', '$cur ${_money(stoneTotal)}'),
              _totalLine('Subtotal', '$cur ${_money(data.subTotal)}'),
              if (data.discount > 0)
                _totalLine('Discount', '- $cur ${_money(data.discount)}'),
              if (data.taxAmount > 0 && (data.taxLabel ?? '').isNotEmpty)
                _totalLine(_taxLabel(data), '$cur ${_money(data.taxAmount)}'),
              pw.SizedBox(height: 6),
              pw.Container(height: 1, color: _border),
              pw.SizedBox(height: 8),
              _totalLine(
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

  static String _taxLabel(ReceiptData data) {
    final rate = data.taxRate;
    if (rate == null) return data.taxLabel ?? 'Tax';
    final pct = rate % 1 == 0
        ? rate.toStringAsFixed(0)
        : rate.toStringAsFixed(2);
    return '${data.taxLabel} ($pct%)';
  }

  static pw.Widget _totalLine(
    String label,
    String value, {
    bool emphasis = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: emphasis ? 11 : 9.5,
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
              fontSize: emphasis ? 13 : 9.5,
              fontWeight: pw.FontWeight.bold,
              color: emphasis ? _gold : _dark,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _a4BalanceBar(ReceiptData data, String cur) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: pw.BoxDecoration(
        color: _dark,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        children: [
          _balanceCell('PAID', '$cur ${_money(data.paidAmount)}', _greenLight),
          _balanceDivider(),
          _balanceCell(
            'REMAINING',
            '$cur ${_money(data.remaining)}',
            data.remaining > 0 ? _redLight : _greenLight,
          ),
          _balanceDivider(),
          _balanceCell('TOTAL', '$cur ${_money(data.grandTotal)}', _gold),
        ],
      ),
    );
  }

  // Lighter variants read better on the dark bar than the badge colours.
  static const _greenLight = PdfColor(0.180, 0.800, 0.443);
  static const _redLight = PdfColor(0.906, 0.298, 0.235);

  static pw.Widget _balanceCell(String label, String value, PdfColor accent) {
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
              fontSize: 12.5,
              fontWeight: pw.FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _balanceDivider() => pw.Container(
        width: 1,
        height: 30,
        margin: const pw.EdgeInsets.symmetric(horizontal: 12),
        color: PdfColors.grey700,
      );

  /// "Today's gold rate" strip. Prints the rate the items were priced at
  /// alongside the day's 24K benchmark.
  static pw.Widget _rateStrip(ReceiptData data, String cur) {
    final used = data.goldRateUsed ?? 0;
    final pure = data.goldRate24k ?? 0;
    final purity = data.goldRatePurity;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: pw.BoxDecoration(
        color: _goldLight,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _gold, width: 0.5),
      ),
      child: pw.Row(
        children: [
          _sectionLabel("TODAY'S GOLD RATE"),
          pw.Spacer(),
          if (used > 0) ...[
            pw.Text(
              '${purity == null ? "Applied" : GoldCalc.purityLabel(purity)}: '
              '$cur ${_money(used)}/g',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
            pw.SizedBox(width: 14),
          ],
          if (pure > 0)
            pw.Text(
              '24K: $cur ${_money(pure)}/g',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _signatureLine(String label) => pw.SizedBox(
        width: 170,
        child: pw.Column(
          children: [
            pw.SizedBox(height: 26),
            pw.Container(height: 0.6, color: _grey),
            pw.SizedBox(height: 4),
            pw.Text(label,
                style: const pw.TextStyle(fontSize: 8, color: _grey)),
          ],
        ),
      );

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
                fontSize: 11,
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
            width: double.infinity,
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
        // Signature lines for a printed A4 invoice.
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 18, bottom: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signatureLine('Customer signature'),
              _signatureLine('Authorised signature'),
            ],
          ),
        ),
        pw.Center(
          child: pw.Text(
            'Generated by Assan Jewel  -  Powered by GOFTECH',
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

  // ══════════════════════════════════════════════════════════════════
  //  THERMAL ROLL (80 mm / 58 mm)
  // ══════════════════════════════════════════════════════════════════

  static pw.Page _rollPage(
    ReceiptData data,
    String cur,
    pw.ThemeData theme,
    pw.MemoryImage? logo,
    String format,
  ) {
    // 58 mm rolls have roughly 48 printable characters; 80 mm about 64.
    // Type sizes are tuned per width rather than shared, because one size
    // that fits 80 mm wraps every line on 58 mm.
    final narrow = format == '58mm';
    final base = narrow ? 7.0 : 8.0;

    return pw.Page(
      pageFormat: getPageFormat(format),
      theme: theme,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          _rollHeader(data, logo, base, narrow),
          _rollDivider(),
          _rollMeta(data, base),
          _rollDivider(),
          ..._rollItems(data, cur, base, narrow),
          _rollDivider(),
          _rollTotals(data, cur, base),
          pw.SizedBox(height: 4),
          _rollDivider(),
          _rollBalance(data, cur, base),
          if (data.hasRateInfo) ...[
            _rollDivider(),
            _rollRates(data, cur, base),
          ],
          _rollFooter(data, base),
        ],
      ),
    );
  }

  static pw.Widget _rollDivider() => pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 5),
        height: 0.7,
        color: _border,
      );

  static pw.Widget _rollHeader(
    ReceiptData data,
    pw.MemoryImage? logo,
    double base,
    bool narrow,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        if (data.showShopLogo && logo != null) ...[
          pw.SizedBox(
            height: narrow ? 30 : 38,
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
          pw.SizedBox(height: 4),
        ],
        pw.Text(
          (data.shopName ?? 'Assan Jewel').toUpperCase(),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: base + 3,
            fontWeight: pw.FontWeight.bold,
            color: _dark,
          ),
        ),
        if ((data.headerNote ?? '').isNotEmpty)
          pw.Text(
            data.headerNote!,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: base - 1,
              color: _dark,
              fontStyle: pw.FontStyle.italic,
            ),
          ),
        if ((data.shopAddress ?? '').isNotEmpty)
          pw.Text(
            data.shopAddress!,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: base - 1, color: _grey),
          ),
        if ((data.shopPhone ?? '').isNotEmpty)
          pw.Text(
            data.shopPhone!,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: base - 1, color: _grey),
          ),
        pw.SizedBox(height: 4),
        pw.Text(
          data.receiptTitle.toUpperCase(),
          style: pw.TextStyle(
            fontSize: base + 1,
            fontWeight: pw.FontWeight.bold,
            color: _dark,
            letterSpacing: 1.6,
          ),
        ),
      ],
    );
  }

  static pw.Widget _rollMeta(ReceiptData data, double base) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _kv('Invoice', data.invoiceNumber ?? '-', base),
        if ((data.date ?? '').isNotEmpty) _kv('Date', data.date!, base),
        _kv(
          'Customer',
          (data.customerName ?? '').isEmpty ? 'Walk-in' : data.customerName!,
          base,
        ),
        if ((data.customerPhone ?? '').isNotEmpty)
          _kv('Phone', data.customerPhone!, base),
        if ((data.paymentStatus ?? '').isNotEmpty)
          _kv('Status', data.paymentStatus!.toUpperCase(), base),
      ],
    );
  }

  /// One item per block rather than per row: a 58 mm roll cannot carry
  /// nine columns, so the breakdown is printed as indented key/value
  /// lines under the item name.
  static List<pw.Widget> _rollItems(
    ReceiptData data,
    String cur,
    double base,
    bool narrow,
  ) {
    final out = <pw.Widget>[];
    for (var i = 0; i < data.items.length; i++) {
      final item = data.items[i];
      out.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(top: i == 0 ? 0 : 6),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      '${i + 1}. ${item.name}'
                      '${item.quantity > 1 ? "  x${item.quantity}" : ""}',
                      style: pw.TextStyle(
                        fontSize: base + 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _dark,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 4),
                  pw.Text(
                    _money(item.price),
                    style: pw.TextStyle(
                      fontSize: base + 0.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _dark,
                    ),
                  ),
                ],
              ),
              if (item.hasMetalBreakdown) ...[
                _rollSub(
                  'Purity',
                  item.purity == null
                      ? '-'
                      : GoldCalc.purityLabel(item.purity),
                  base,
                ),
                _rollSub('Net wt', '${_weight(item.netWeight)} g', base),
                if ((item.wastageGrams ?? 0) > 0)
                  _rollSub(
                    'Polish/wastage',
                    '${_weight(item.wastageGrams)} g',
                    base,
                  ),
                _rollSub('Total wt', '${_weight(item.totalWeight)} g', base),
                if ((item.ratePerGram ?? 0) > 0)
                  _rollSub(
                    'Rate',
                    '$cur ${_money(item.ratePerGram!)}/g',
                    base,
                  ),
                if ((item.goldValue ?? 0) > 0)
                  _rollSub('Metal value', _money(item.goldValue!), base),
                if ((item.makingCharge ?? 0) > 0)
                  _rollSub('Making', _money(item.makingCharge!), base),
                if ((item.stonePrice ?? 0) > 0)
                  _rollSub('Stone', _money(item.stonePrice!), base),
              ] else if (item.detail.isNotEmpty)
                _rollSub('Details', item.detail, base),
            ],
          ),
        ),
      );
    }
    return out;
  }

  static pw.Widget _rollSub(String label, String value, double base) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 10, top: 1.5),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: base - 1, color: _grey),
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: base - 1, color: _dark),
          ),
        ],
      ),
    );
  }

  static pw.Widget _rollTotals(ReceiptData data, String cur, double base) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _kv('Subtotal', '$cur ${_money(data.subTotal)}', base),
        if (data.discount > 0)
          _kv('Discount', '- $cur ${_money(data.discount)}', base),
        if (data.taxAmount > 0 && (data.taxLabel ?? '').isNotEmpty)
          _kv(_taxLabel(data), '$cur ${_money(data.taxAmount)}', base),
        pw.SizedBox(height: 3),
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                'GRAND TOTAL',
                style: pw.TextStyle(
                  fontSize: base + 2,
                  fontWeight: pw.FontWeight.bold,
                  color: _dark,
                ),
              ),
            ),
            pw.Text(
              '$cur ${_money(data.grandTotal)}',
              style: pw.TextStyle(
                fontSize: base + 2,
                fontWeight: pw.FontWeight.bold,
                color: _dark,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _rollBalance(ReceiptData data, String cur, double base) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _kv('Paid', '$cur ${_money(data.paidAmount)}', base),
        _kv('Remaining', '$cur ${_money(data.remaining)}', base, bold: true),
      ],
    );
  }

  static pw.Widget _rollRates(ReceiptData data, String cur, double base) {
    final used = data.goldRateUsed ?? 0;
    final pure = data.goldRate24k ?? 0;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        if (used > 0)
          _kv(
            data.goldRatePurity == null
                ? 'Rate applied'
                : '${GoldCalc.purityLabel(data.goldRatePurity)} rate',
            '$cur ${_money(used)}/g',
            base,
          ),
        if (pure > 0) _kv('24K rate', '$cur ${_money(pure)}/g', base),
      ],
    );
  }

  static pw.Widget _rollFooter(ReceiptData data, double base) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.SizedBox(height: 8),
        if ((data.footerMessage ?? '').isNotEmpty)
          pw.Text(
            data.footerMessage!,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: base,
              fontWeight: pw.FontWeight.bold,
              color: _dark,
            ),
          ),
        if ((data.terms ?? '').isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            data.terms!,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: base - 1.5,
              color: _grey,
              lineSpacing: 1.5,
            ),
          ),
        ],
        pw.SizedBox(height: 6),
        pw.Text(
          'Powered by GOFTECH',
          style: pw.TextStyle(fontSize: base - 2, color: _grey),
        ),
        // Feed a little blank roll so the cutter does not clip the text.
        pw.SizedBox(height: 14),
      ],
    );
  }

  static pw.Widget _kv(
    String label,
    String value,
    double base, {
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: base, color: _grey),
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: base,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: _dark,
            ),
          ),
        ],
      ),
    );
  }

  // ── Formatting ────────────────────────────────────────────────────

  /// Thousands-separated whole currency. Handles negatives, which the
  /// previous implementation grouped from the minus sign and rendered as
  /// e.g. `-1,23,4`.
  static String _money(double v) {
    final negative = v < 0;
    final digits = v.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return negative ? '-${buf.toString()}' : buf.toString();
  }

  static String _weight(double? v) =>
      v == null ? '-' : GoldCalc.trimWeight(v);

  // ══════════════════════════════════════════════════════════════════
  //  OUTPUT
  // ══════════════════════════════════════════════════════════════════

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

      final cleanName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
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

  /// Sends [pdfBytes] to the platform print dialog.
  ///
  /// [printerType] is passed through so the dialog opens on the right
  /// paper size — printing an 80 mm receipt while the dialog defaults to
  /// A4 is what made thermal output come out scaled and off-centre.
  static Future<bool> printReceiptPdf(
    Uint8List pdfBytes, {
    String printerType = 'A4',
  }) async {
    try {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdfBytes,
        format: getPageFormat(printerType),
        name: 'Receipt',
      );
      return true;
    } catch (e) {
      debugPrint("❌ Print error: $e");
      return false;
    }
  }
}
