import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../cards/presentation/virtual_card_view.dart';
import '../data/dashboard_providers.dart';

/// Moje otvorene kartice na Početnoj: horizontalna lista s tačkama ispod (1b). Nije `PageView`, jer on traži fiksnu
/// visinu, a red ispod kartice (tip, status, balans) se na uskom ekranu prelama u dva reda.
class CardCarousel extends ConsumerStatefulWidget {
  const CardCarousel({super.key, required this.cards});

  final List<CardResponse> cards;

  @override
  ConsumerState<CardCarousel> createState() => _CardCarouselState();
}

class _CardCarouselState extends ConsumerState<CardCarousel> {
  static const double _step = AppConstants.carouselCardWidth + AppConstants.spacingRow;

  final ScrollController _controller = ScrollController();
  int _current = 0;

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

  // Tačka prati karticu najbližu lijevoj ivici, a na kraju liste zadnju karticu
  void _onScroll() {
    final position = _controller.position;
    final last = widget.cards.length - 1;
    final current =
        position.pixels >= position.maxScrollExtent ? last : (position.pixels / _step).round().clamp(0, last);
    if (current != _current) {
      setState(() => _current = current);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hidden = ref.watch(amountsHiddenProvider);
    final cards = widget.cards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Kartice počinju poravnate sa sekcijama, a skrolaju do ivice ekrana (1b)
        SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppConstants.spacingRow),
                SizedBox(
                  width: AppConstants.carouselCardWidth,
                  child: InkWell(
                    onTap: () => context.push(AppRoutes.cardDetails(cards[i].id)),
                    borderRadius: BorderRadius.circular(AppConstants.radiusCard),
                    child: VirtualCardView(card: cards[i], showName: true, hideBalance: hidden),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (cards.length > 1) ...[
          const SizedBox(height: AppConstants.spacingRow),
          _Dots(count: cards.length, current: _current),
        ],
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inactive = context.torvinColors.carouselDot;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: AppConstants.carouselDotGap),
          Container(
            width: i == current ? AppConstants.carouselDotActiveWidth : AppConstants.carouselDotSize,
            height: AppConstants.carouselDotSize,
            decoration: BoxDecoration(
              color: i == current ? scheme.primary : inactive,
              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
            ),
          ),
        ],
      ],
    );
  }
}
