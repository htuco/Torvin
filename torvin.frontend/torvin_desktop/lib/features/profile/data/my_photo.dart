import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/image_file.dart';
import '../../administrators/data/administrator_providers.dart';
import '../../anomalies/data/anomaly_providers.dart';
import '../../audit/data/audit_providers.dart';
import '../../cards/data/card_providers.dart';
import '../../news/data/news_providers.dart';
import '../../reversals/data/reversal_providers.dart';

/// Ključ slike prijavljenog administratora (`/me`), za korisnički blok. `null` dok slike nema.
class MyPhoto extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    // Druga prijava je drugi administrator
    ref.watch(signInCountProvider);
    return _key(await ref.read(apiClientProvider).get('/me'));
  }

  Future<void> set(ImageFile image) async => _changed(
    await ref
        .read(apiClientProvider)
        .putForm(
          '/me/photo',
          fields: const {},
          file: UploadFile(field: 'image', bytes: image.bytes, fileName: image.name, contentType: image.contentType),
        ),
  );

  Future<void> remove() async => _changed(await ref.read(apiClientProvider).delete('/me/photo'));

  /// Otvoreni ekran na kojem je administrator naveden ima stari ključ, pa se ponovo učita.
  void _changed(Map<String, dynamic>? profile) {
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(_key(profile));
    ref
      ..invalidate(administratorListProvider)
      ..invalidate(newsListProvider)
      ..invalidate(newsDetailProvider)
      ..invalidate(auditListProvider)
      ..invalidate(anomalyListProvider)
      ..invalidate(cardHistoryProvider)
      ..invalidate(reversalDetailProvider);
  }

  static String? _key(Map<String, dynamic>? profile) => profile!['photoKey'] as String?;
}

final myPhotoProvider = AsyncNotifierProvider.autoDispose<MyPhoto, String?>(MyPhoto.new, retry: noRetry);
