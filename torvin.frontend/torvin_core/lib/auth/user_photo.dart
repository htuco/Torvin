import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/no_retry.dart';
import 'auth_providers.dart';

/// Profilna slika po `photoUrl`. Ide kroz `ApiClient`, jer ruta traži token.
final userPhotoProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, photoUrl) async {
    final bytes = (await ref.read(apiClientProvider).download(photoUrl)).bytes;
    // Kao kod slike obavijesti: `v` u adresi mijenja se s novom slikom, a greška se ne pamti
    ref.keepAlive();
    return bytes;
  },
  retry: noRetry,
);
