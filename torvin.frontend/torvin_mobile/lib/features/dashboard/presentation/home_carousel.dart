import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../news/data/news_providers.dart';
import '../../notifications/data/notification_providers.dart';
import 'balance_card.dart';
import 'carousel_dots.dart';

/// Glavni widget Početne: ukupan balans, a iza njega najnovije obavijesti. Bez obavijesti (i dok se učitavaju ili
/// ako se ne učitaju) ostaje sama kartica balansa, jer Početna zbog njih ne smije stati.
class HomeCarousel extends ConsumerStatefulWidget {
  const HomeCarousel({super.key, required this.balances});

  final List<CurrencyBalanceResponse> balances;

  @override
  ConsumerState<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends ConsumerState<HomeCarousel> with AutomaticKeepAliveClientMixin {
  /// Karusel je prva sekcija lijene liste. Bez ovoga bi se poslije skrola do dna i nazad novosti tražile ponovo.
  @override
  bool get wantKeepAlive => true;

  final ScrollController _controller = ScrollController();
  int _current = 0;
  double? _width;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _controller.position;
    final current = (position.pixels / position.viewportDimension).round();
    if (current != _current) {
      setState(() => _current = current);
    }
  }

  /// `PageScrollPhysics` pri promjeni širine (rotacija) zadrži pomak u pikselima, pa bi ostale dvije polovine strana.
  void _keepPage(double width) {
    if (_width != null && _width != width) {
      final page = _current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.jumpTo(page * width);
        }
      });
    }
    _width = width;
  }

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Nova sistemska obavijest može biti nova novost, pa se karusel učita iznova, kao lista na tabu Obavijesti
    ref.listen(notificationPollerProvider, (previous, next) {
      if (previous != null && next > previous) {
        ref.invalidate(latestNewsProvider);
      }
    });
    final news = ref.watch(latestNewsProvider).value ?? const <NewsResponse>[];
    final balance = BalanceCard(balances: widget.balances);
    if (news.isEmpty) {
      return _inset(balance);
    }

    final pages = [balance, for (final item in news) _NewsSlide(news: item)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nije `PageView`, jer on traži fiksnu visinu, a kartica balansa raste s brojem valuta
        LayoutBuilder(
          builder: (context, constraints) {
            _keepPage(constraints.maxWidth);
            return SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              physics: const PageScrollPhysics(),
              // Sjena strane novosti ide van okvira liste
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final page in pages) SizedBox(width: constraints.maxWidth, child: _inset(page))],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppConstants.spacingRow),
        CarouselDots(count: pages.length, current: _current.clamp(0, pages.length - 1)),
      ],
    );
  }
}

/// Strana karusela s jednom obavijesti. Visinu joj daje kartica balansa, pa sama ne traži svoju (`Positioned.fill`).
class _NewsSlide extends StatelessWidget {
  const _NewsSlide({required this.news});

  final NewsResponse news;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppConstants.radiusCard);

    // Naslov je 15 s visinom reda 20, kao red liste novosti
    final titleHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: radius, boxShadow: const [AppConstants.cardShadow]),
            child: Material(
              color: theme.colorScheme.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: InkWell(
                borderRadius: radius,
                onTap: () => context.push(AppRoutes.newsDetails(news.id)),
                child: Padding(
                  padding: const EdgeInsets.all(AppConstants.spacingRow),
                  child: Row(
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) => NewsImage(
                          news.imageUrl,
                          width: AppConstants.newsSlideImageWidth,
                          height: constraints.maxHeight,
                        ),
                      ),
                      const SizedBox(width: AppConstants.spacingRow),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                news.title,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  height: titleHeight,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: AppConstants.spacingXS),
                            Text(
                              DateFormatter.date(news.publishedAt),
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
