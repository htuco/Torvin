import 'dart:typed_data';

/// Fajl preuzet sa servera i naziv koji server predlaže.
class DownloadedFile {
  const DownloadedFile({required this.bytes, required this.fileName});

  final Uint8List bytes;

  /// Prijedlog naziva; `null` kad ga server nije poslao.
  final String? fileName;

  static final RegExp _fileName = RegExp('filename="?([^";]+)"?', caseSensitive: false);

  /// Naziv iz zaglavlja `Content-Disposition`, bez putanje, jer se koristi samo kao prijedlog pri snimanju.
  static String? nameFrom(String? contentDisposition) {
    final name = _fileName.firstMatch(contentDisposition ?? '')?.group(1)?.split(RegExp(r'[\\/]')).last.trim();
    return name == null || name.isEmpty ? null : name;
  }
}
