import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;

/// ================= EXPORT SERVICE =================
class ReportExportService {
  Future<File> exportCSV(String fileName, List<List<dynamic>> rows) async {
    String csv = const ListToCsvConverter().convert(rows);
    final dir = await getApplicationDocumentsDirectory();
    final file = File("${dir.path}/$fileName.csv");
    return await file.writeAsString(csv);
  }

  Future<File> exportPDF(String fileName, List<List<dynamic>> rows) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (context) {
          return pw.Table.fromTextArray(data: rows);
        },
      ),
    );
    final dir = await getApplicationDocumentsDirectory();
    final file = File("${dir.path}/$fileName.pdf");
    await file.writeAsBytes(await pdf.save());
    return file;
  }
}