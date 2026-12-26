import 'dart:typed_data';

/// Tip slike po prvim bajtovima, kao `ImageUpload.DetectType` na backendu. Ekstenzija se ne gleda: server odbija sliku
/// čiji je prijavljeni tip drugačiji od stvarnog, pa PNG nazvan `.jpg` ide kao PNG. `null` kad nije JPEG, PNG ni WebP.
String? imageContentType(Uint8List bytes) {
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

bool _hasAt(Uint8List bytes, int offset, List<int> signature) {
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
