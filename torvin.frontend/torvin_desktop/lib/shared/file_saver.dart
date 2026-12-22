import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

/// Snimanje preuzetog PDF-a tamo gdje administrator izabere ("Snimi kao").
class FileSaver {
  const FileSaver();

  /// Naziv sačuvanog fajla, ili `null` kad administrator odustane od izbora mjesta.
  Future<String?> savePdf(DownloadedFile file, {required String fallbackName}) async {
    final location = await getSaveLocation(
      suggestedName: file.fileName ?? fallbackName,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf']),
      ],
    );
    if (location == null) {
      return null;
    }

    return write(location.path, file.bytes);
  }

  /// Windows ne doda ekstenziju kad je administrator obriše iz naziva. Tada nije ni pitao za prepisivanje fajla s
  /// ekstenzijom, pa se postojeći ne dira (`PathExistsException`).
  static Future<String> write(String chosenPath, List<int> bytes) async {
    final hasExtension = chosenPath.toLowerCase().endsWith('.pdf');
    final file = File(hasExtension ? chosenPath : '$chosenPath.pdf');
    if (!hasExtension && await file.exists()) {
      throw PathExistsException(file.path, const OSError());
    }
    await file.writeAsBytes(bytes, flush: true);
    return file.path.split(Platform.pathSeparator).last;
  }
}

/// Iza providera, jer u testu nema sistemskog dijaloga.
final fileSaverProvider = Provider<FileSaver>((ref) => const FileSaver());
