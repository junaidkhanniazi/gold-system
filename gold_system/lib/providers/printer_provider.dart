// import 'dart:typed_data';

// import 'package:assan_jewel/services/receipt_pdf_service.dart';
// import 'package:flutter/material.dart';
// import 'package:assan_jewel/models/receipt_data.dart';
 
// class PrinterProvider extends ChangeNotifier {
//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//   // STATE VARIABLES
//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

//   String _selectedPrinterType = 'A4'; // A4, 80mm, 58mm
//   bool _isLoading = false;
//   String? _errorMessage;
//   String? _successMessage;
//   String? _downloadPath;

//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//   // GETTERS
//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

//   String get selectedPrinterType => _selectedPrinterType;
//   bool get isLoading => _isLoading;
//   String? get errorMessage => _errorMessage;
//   String? get successMessage => _successMessage;
//   String? get downloadPath => _downloadPath;

//   List<String> get availablePrinters => ['A4', '80mm', '58mm'];

//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//   // METHODS
//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

//   void selectPrinter(String printerType) {
//     if (!availablePrinters.contains(printerType)) {
//       _errorMessage = 'Invalid printer type';
//       notifyListeners();
//       return;
//     }

//     _selectedPrinterType = printerType;
//     _errorMessage = null;
//     _successMessage = null;
//     notifyListeners();

//     debugPrint('🖨️ Printer selected: $printerType');
//   }

//   void _setLoading(bool value) {
//     _isLoading = value;
//     notifyListeners();
//   }

//   void _setError(String? message) {
//     _errorMessage = message;
//     _successMessage = null;
//     notifyListeners();
//   }

//   void _setSuccess(String message) {
//     _successMessage = message;
//     _errorMessage = null;
//     notifyListeners();
//   }

//   void clearMessages() {
//     _errorMessage = null;
//     _successMessage = null;
//     _downloadPath = null;
//     notifyListeners();
//   }

//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//   // CORE FUNCTIONS
//   // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

//   /// Generate PDF with selected printer type
//   Future<Uint8List?> _generatePdf(ReceiptData data) async {
//     try {
//       final pdfBytes = await ReceiptPdfService.generateWithPrinterType(
//         data,
//         printerType: _selectedPrinterType,
//       );
//       return pdfBytes;
//     } catch (e) {
//       _setError('Failed to generate PDF: $e');
//       debugPrint('❌ PDF Generation Error: $e');
//       return null;
//     }
//   }

//   /// Print receipt using default printer dialog
//   Future<bool> printReceipt(ReceiptData data) async {
//     _setLoading(true);
//     clearMessages();

//     try {
//       final pdfBytes = await _generatePdf(data);

//       if (pdfBytes == null) {
//         _setLoading(false);
//         return false;
//       }

//       final success = await ReceiptPdfService.printReceiptPdf(pdfBytes);

//       if (success) {
//         _setSuccess(
//           '✅ Receipt sent to printer: $_selectedPrinterType',
//         );
//         debugPrint('✅ Print successful for $_selectedPrinterType');
//       } else {
//         _setError('Failed to print. Please try again.');
//       }

//       _setLoading(false);
//       return success;
//     } catch (e) {
//       _setError('Print error: $e');
//       _setLoading(false);
//       debugPrint('❌ Print Exception: $e');
//       return false;
//     }
//   }

//   /// Download receipt as PDF
//   Future<bool> downloadReceipt(ReceiptData data) async {
//     _setLoading(true);
//     clearMessages();

//     try {
//       final pdfBytes = await _generatePdf(data);

//       if (pdfBytes == null) {
//         _setLoading(false);
//         return false;
//       }

//       final fileName = 'receipt_${data.invoiceNumber ?? "unknown"}.pdf';
//       final filePath = await ReceiptPdfService.downloadReceiptPdf(
//         fileName,
//         pdfBytes,
//       );

//       if (filePath != null) {
//         _downloadPath = filePath;
//         _setSuccess('✅ Receipt saved to downloads\n$filePath');
//         debugPrint('✅ Download successful: $filePath');
//       } else {
//         _setError('Failed to save PDF');
//       }

//       _setLoading(false);
//       return filePath != null;
//     } catch (e) {
//       _setError('Download error: $e');
//       _setLoading(false);
//       debugPrint('❌ Download Exception: $e');
//       return false;
//     }
//   }

//   /// Get printer type icon
//   IconData getPrinterIcon(String printerType) {
//     switch (printerType) {
//       case '80mm':
//       case '58mm':
//         return Icons.local_shipping; // Thermal printer icon
//       case 'A4':
//       default:
//         return Icons.print; // Regular printer icon
//     }
//   }

//   /// Get printer type display name
//   String getPrinterDisplayName(String printerType) {
//     switch (printerType) {
//       case '58mm':
//         return '📋 58mm Thermal';
//       case '80mm':
//         return '📋 80mm Thermal';
//       case 'A4':
//       default:
//         return '🖨️ A4 Paper';
//     }
//   }
// }

import 'dart:typed_data';

import 'package:assan_jewel/services/receipt_pdf_service.dart';
import 'package:flutter/material.dart';
import 'package:assan_jewel/models/receipt_data.dart';

class PrinterProvider extends ChangeNotifier {
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // STATE VARIABLES
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  String _selectedPrinterType = 'A4'; // A4, 80mm, 58mm
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  String? _downloadPath;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // GETTERS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  String get selectedPrinterType => _selectedPrinterType;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  String? get downloadPath => _downloadPath;

  List<String> get availablePrinters => ['A4', '80mm', '58mm'];

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // METHODS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  void selectPrinter(String printerType) {
    if (!availablePrinters.contains(printerType)) {
      _errorMessage = 'Invalid printer type';
      notifyListeners();
      return;
    }

    _selectedPrinterType = printerType;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    debugPrint(' Printer selected: $printerType');
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? message) {
    _errorMessage = message;
    _successMessage = null;
    notifyListeners();
  }

  void _setSuccess(String message) {
    _successMessage = message;
    _errorMessage = null;
    notifyListeners();
  }

  void clearMessages() {
    _errorMessage = null;
    _successMessage = null;
    _downloadPath = null;
    notifyListeners();
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // CORE FUNCTIONS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Generate PDF with selected printer type
  Future<Uint8List?> _generatePdf(ReceiptData data) async {
    try {
      final pdfBytes = await ReceiptPdfService.generateWithPrinterType(
        data,
        printerType: _selectedPrinterType,
      );
      return pdfBytes;
    } catch (e) {
      _setError('Failed to generate PDF: $e');
      debugPrint(' PDF Generation Error: $e');
      return null;
    }
  }

  /// Print receipt using default printer dialog
  Future<bool> printReceipt(ReceiptData data) async {
    _setLoading(true);
    clearMessages();

    try {
      final pdfBytes = await _generatePdf(data);

      if (pdfBytes == null) {
        _setLoading(false);
        return false;
      }

      final success = await ReceiptPdfService.printReceiptPdf(pdfBytes);

      if (success) {
        _setSuccess(
          ' Receipt sent to printer: $_selectedPrinterType',
        );
        debugPrint(' Print successful for $_selectedPrinterType');
      } else {
        _setError('Failed to print. Please try again.');
      }

      _setLoading(false);
      return success;
    } catch (e) {
      _setError('Print error: $e');
      _setLoading(false);
      debugPrint('Print Exception: $e');
      return false;
    }
  }

  /// Download receipt as PDF
  Future<bool> downloadReceipt(ReceiptData data) async {
    _setLoading(true);
    clearMessages();

    try {
      final pdfBytes = await _generatePdf(data);

      if (pdfBytes == null) {
        _setLoading(false);
        return false;
      }

      final fileName = 'receipt_${data.invoiceNumber ?? "unknown"}.pdf';
      final filePath = await ReceiptPdfService.downloadReceiptPdf(
        fileName,
        pdfBytes,
      );

      if (filePath != null) {
        _downloadPath = filePath;
        _setSuccess('Receipt saved to downloads\n$filePath');
        debugPrint(' Download successful: $filePath');
      } else {
        _setError('Failed to save PDF');
      }

      _setLoading(false);
      return filePath != null;
    } catch (e) {
      _setError('Download error: $e');
      _setLoading(false);
      debugPrint('Download Exception: $e');
      return false;
    }
  }

  /// Get printer type icon
  IconData getPrinterIcon(String printerType) {
    switch (printerType) {
      case '80mm':
      case '58mm':
        return Icons.local_shipping; // Thermal printer icon
      case 'A4':
      default:
        return Icons.print; // Regular printer icon
    }
  }

  /// Get printer type display name
  String getPrinterDisplayName(String printerType) {
    switch (printerType) {
      case '58mm':
        return ' 58mm Thermal';
      case '80mm':
        return ' 80mm Thermal';
      case 'A4':
      default:
        return 'A4 Paper';
    }
  }
}