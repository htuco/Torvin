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

  /// Strana je iste širine za balans i novost, pa im je uz isti omjer i visina ista.
  static Widget _slide(Widget child) => _inset(
    Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
        child: child,
      ),
    ),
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
      return _slide(balance);
    }

    final pages = [balance, for (final item in news) _NewsSlide(news: item)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nije `PageView`, jer on traži fiksnu visinu, a ovdje je daje omjer strane
        LayoutBuilder(
          builder: (context, constraints) {
            _keepPage(constraints.maxWidth);
            return SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              physics: const PageScrollPhysics(),
              // Sjena strane novosti ide van okvira liste
              clipBehavior: Clip.none,
              child: Row(
                children: [for (final page in pages) SizedBox(width: constraints.maxWidth, child: _slide(page))],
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

/// Strana karusela s jednom obavijesti: samo slika preko cijele strane (naslov je na slici i na detaljima). Širinu
/// i visinu daje omjer slike, isti kao kod kartice balansa.
class _NewsSlide extends StatelessWidget {
  _NewsSlide({required this.news}) : super(key: ValueKey('news-slide-${news.id}'));

  final NewsResponse news;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppConstants.radiusCard);

    return AspectRatio(
      aspectRatio: AppConstants.homeSlideRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: radius,
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    NewsImage(news.imageUrl, width: constraints.maxWidth, height: constraints.maxHeight),
              ),
            ),
          ),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: news.title,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(borderRadius: radius, onTap: () => context.push(AppRoutes.newsDetails(news.id))),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
