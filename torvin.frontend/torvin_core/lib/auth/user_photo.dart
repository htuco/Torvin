import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/no_retry.dart';
import 'auth_providers.dart';

/// Profilna slika po ključu (`photoKey`), koji server šalje uz ime osobe. Ide kroz `ApiClient`, jer ruta traži token.
/// Ista osoba u više redova je jedan poziv.
final userPhotoProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, photoKey) async {
    final bytes = (await ref.read(apiClientProvider).download('/photos/$photoKey')).bytes;
    // Kao kod slike obavijesti: ključ se mijenja s novom slikom, a greška se ne pamti
    ref.keepAlive();
    return bytes;
  },
  retry: noRetry,
);
