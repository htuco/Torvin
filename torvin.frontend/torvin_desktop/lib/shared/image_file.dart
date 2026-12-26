import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Slika izabrana s diska (obavijest, slika administratora), s tipom iz sadržaja.
class ImageFile {
  const ImageFile({required this.bytes, required this.name, required this.contentType});

  final Uint8List bytes;
  final String name;
  final String contentType;

  /// Tip po prvim bajtovima, kao `ImageUpload.DetectType` na backendu. Ekstenzija se ne gleda: server odbija sliku čiji
  /// je prijavljeni tip drugačiji od stvarnog, pa PNG nazvan `.jpg` ide kao PNG. `null` kad fajl nije JPEG, PNG ni WebP.
  static String? contentTypeOf(Uint8List bytes) {
    if (_hasAt(bytes, 0, const [0xFF, 0xD8, 0xFF])) {
      return 'image/jpeg';
    }
    if (_hasAt(bytes, 0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    // "RIFF", četiri bajta veličine, pa "WEBP"
    if (_hasAt(bytes, 0, 'RIFF'.codeUnits) && _hasAt(bytes, 8, 'WEBP'.codeUnits)) {
      return 'image/webp';
    }
    return null;
  }

  static bool _hasAt(Uint8List bytes, int offset, List<int> signature) {
    if (bytes.length < offset + signature.length) {
      return false;
    }
    for (final (index, byte) in signature.indexed) {
      if (bytes[offset + index] != byte) {
        return false;
      }
    }
    return true;
  }
}

/// Izabran fajl se ne može koristiti; poruka ide ispod slike.
class ImageFileException implements Exception {
  const ImageFileException(this.message);

  final String message;
}

/// Izbor slike s diska.
class ImageFilePicker {
  const ImageFilePicker();

  static const String invalidMessage = 'Slika mora biti JPEG, PNG ili WebP.';
  static const String tooLargeMessage = 'Slika je prevelika. Najveća dozvoljena veličina je $_maxMegabytes MB.';

  /// Gornja granica koju server uopšte dozvoljava za `NEWS_IMAGE_MAX_BYTES`. Tačnu granicu javlja server, a ova čuva
  /// aplikaciju od učitavanja ogromnog fajla.
  static const int _maxMegabytes = 10;
  static const int maxBytes = _maxMegabytes * 1024 * 1024;

  /// `null` kad administrator odustane.
  Future<ImageFile?> pick() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Slike', extensions: ['jpg', 'jpeg', 'png', 'webp'], mimeTypes: ['image/*']),
      ],
    );
    if (file == null) {
      return null;
    }
    if (await file.length() > maxBytes) {
      throw const ImageFileException(tooLargeMessage);
    }
    return read(await file.readAsBytes(), file.name);
  }

  static ImageFile read(Uint8List bytes, String name) {
    final contentType = ImageFile.contentTypeOf(bytes);
    if (contentType == null) {
      throw const ImageFileException(invalidMessage);
    }
    return ImageFile(bytes: bytes, name: name, contentType: contentType);
  }
}

/// Iza providera, jer u testu nema sistemskog dijaloga.
final imageFilePickerProvider = Provider<ImageFilePicker>((ref) => const ImageFilePicker());
