import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../auth/auth_providers.dart';
import '../state/no_retry.dart';
import '../theme/app_constants.dart';

/// Slika obavijesti po `imageUrl`. Ide kroz `ApiClient`, jer ruta traži token, koji `Image.network` ne šalje.
final newsImageProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, imageUrl) async {
    final bytes = (await ref.read(apiClientProvider).download(imageUrl)).bytes;
    // Uspješno preuzeta slika ostaje, a `v` u adresi mijenja se s izmjenom. Greška se ne pamti
    ref.keepAlive();
    return bytes;
  },
  retry: noRetry,
);

/// Slika obavijesti sa servera, u okviru zadate veličine.
class NewsImage extends ConsumerWidget {
  const NewsImage(this.imageUrl, {super.key, this.width, required this.height});

  final String imageUrl;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(newsImageProvider(imageUrl));

    return NewsImageFrame(
      bytes: image.value,
      icon: image.hasError ? LucideIcons.imageOff : LucideIcons.image,
      width: width,
      height: height,
    );
  }
}

/// Okvir slike sa zaobljenjem 12. Dok slike nema (učitavanje, greška, nije izabrana) stoji ikona na sivoj podlozi.
class NewsImageFrame extends StatelessWidget {
  const NewsImageFrame({super.key, required this.bytes, required this.icon, this.width, required this.height});

  final Uint8List? bytes;
  final IconData icon;

  /// `null` je cijela dostupna širina.
  final double? width;
  final double height;

  /// Slika puni okvir i po visini, pa se široka (do 3:1) dekodira šire od okvira, da ne bude mutna.
  static const double _widestRatio = 3;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = this.bytes;
    Widget placeholder(IconData icon) => Center(
      child: Icon(icon, size: AppConstants.iconSize, color: scheme.onSurfaceVariant),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
      child: Container(
        width: width ?? double.infinity,
        height: height,
        color: scheme.surfaceContainerHigh,
        child: bytes == null
            ? placeholder(icon)
            : LayoutBuilder(
                // Dekodira se na veličinu blisku prikazu, da deset velikih slika u tabeli ne zauzme memoriju
                builder: (context, constraints) => Image.memory(
                  bytes,
                  width: constraints.maxWidth,
                  height: height,
                  fit: BoxFit.cover,
                  cacheWidth:
                      (math.max(constraints.maxWidth, height * _widestRatio) * MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => placeholder(LucideIcons.imageOff),
                ),
              ),
      ),
    );
  }
}
