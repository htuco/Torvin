import 'dart:typed_data';

/// Fajl koji se šalje uz multipart formu.
class UploadFile {
  const UploadFile({required this.field, required this.bytes, required this.fileName, required this.contentType});

  /// Naziv polja forme na serveru.
  final String field;
  final Uint8List bytes;
  final String fileName;
  final String contentType;
}
