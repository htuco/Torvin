import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:torvin_core/torvin_core.dart';

/// Štampač ili sistemski dijalog je javio grešku.
class DocumentPrintException implements Exception {
  const DocumentPrintException();

  static const String message = 'Provjerite štampač i pokušajte ponovo.';
}

/// Ispis PDF-a kroz sistemski dijalog štampača.
class DocumentPrinter {
  const DocumentPrinter();

  /// `false` kad administrator zatvori dijalog bez ispisa. Na Windowsu se stranica ne prilagođava papiru, pa bi položen
  /// PDF (`landscape`) na uspravnom papiru bio odsječen.
  Future<bool> printPdf(DownloadedFile file, {required String fallbackName, required bool landscape}) async {
    try {
      return await Printing.layoutPdf(
        name: file.fileName ?? fallbackName,
        format: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        // PDF je gotov sa servera, pa se ne pravi ponovo za izabrani papir
        dynamicLayout: false,
        onLayout: (_) => file.bytes,
      );
    } on Object {
      // Paket grešku štampača baca kao običan tekst, a ne kao `Exception`
      throw const DocumentPrintException();
    }
  }
}

/// Iza providera, jer u testu nema štampača.
final documentPrinterProvider = Provider<DocumentPrinter>((ref) => const DocumentPrinter());
