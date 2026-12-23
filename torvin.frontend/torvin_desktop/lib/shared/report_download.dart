import 'dart:io';

import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

import 'file_saver.dart';

/// Fajl nije sačuvan; poruka kaže šta administrator može uraditi.
class ReportSaveException implements Exception {
  const ReportSaveException(this.message);

  final String message;
}

/// Sačuva preuzet PDF i vrati naziv fajla, ili `null` kad administrator odustane od izbora mjesta.
Future<String?> saveReport(FileSaver saver, DownloadedFile file, {required String fallbackName}) async {
  const notSaved = ReportSaveException('Provjerite da fajl nije otvoren u drugom programu i da imate pristup folderu.');
  try {
    return await saver.savePdf(file, fallbackName: fallbackName);
  } on PathExistsException {
    throw const ReportSaveException('Fajl s tim nazivom već postoji. Izaberite drugi naziv.');
  } on FileSystemException {
    throw notSaved;
  } on PlatformException {
    throw notSaved;
  }
}
