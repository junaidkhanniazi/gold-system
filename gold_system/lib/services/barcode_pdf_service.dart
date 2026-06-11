import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:barcode/barcode.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/jewellery_item_model.dart';

class BarcodePdfService {

  static Future<void> generateBarcodePdf(
    JewelleryItemModel item,
    int count,
  ) async {

    final pdf = pw.Document();

    final barcode = Barcode.code128();

    final font = await PdfGoogleFonts.notoSansRegular();

    final labels = List.generate(count, (index) {

      return pw.Container(
        width: 200,
        height: 110,
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.5),
        ),

        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,

          children: [

            /// TAG NUMBER
            pw.Text(
              item.tagNumber ?? "",
              style: pw.TextStyle(
                font: font,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),

            pw.SizedBox(height: 4),

            /// BARCODE
            pw.BarcodeWidget(
              barcode: barcode,
              data: item.barcode ?? "",
              width: 160,
              height: 50,
              drawText: true,
            ),

            pw.SizedBox(height: 4),

            /// ITEM NAME
            pw.Text(
              item.name ?? "",
              style: pw.TextStyle(
                font: font,
                fontSize: 9,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      );

    });

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Wrap(
            spacing: 10,
            runSpacing: 10,
            children: labels,
          ),
        ],
      ),
    );

    final directory = await getApplicationDocumentsDirectory();

    final file = File(
      "${directory.path}/${item.name}_barcodes.pdf",
    );

    await file.writeAsBytes(await pdf.save());

    debugPrint("PDF Saved: ${file.path}");
  }
}