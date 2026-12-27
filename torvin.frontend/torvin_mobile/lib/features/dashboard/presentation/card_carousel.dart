import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../cards/presentation/card_opening.dart';
import '../../cards/presentation/virtual_card_view.dart';
import 'carousel_dots.dart';

/// Moje otvorene kartice na Početnoj: horizontalna lista s tačkama ispod (v3 §3). Ispod kartica nema ničega: sve
/// akcije i stanje su na detaljima, koje otvara dodir.
class CardCarousel extends StatefulWidget {
  const CardCarousel({super.key, required this.cards});

  final List<CardResponse> cards;

  @override
  State<CardCarousel> createState() => _CardCarouselState();
}

class _CardCarouselState extends State<CardCarousel> {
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
    final cards = widget.cards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Kartice počinju poravnate sa sekcijama, a skrolaju do ivice ekrana (1b)
        SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          // Sjena kartice ide van okvira liste
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppConstants.spacingRow),
                SizedBox(
                  // Kao u snopu: let prati karticu i kad se redoslijed promijeni
                  key: ValueKey(cards[i].id),
                  width: AppConstants.carouselCardWidth,
                  child: InkWell(
                    onTap: () => openCard(context, cards[i], from: CardPlace.home),
                    borderRadius: BorderRadius.circular(AppConstants.radiusCard),
                    child: CardHero(
                      card: cards[i],
                      place: CardPlace.home,
                      child: VirtualCardView.face(cards[i]),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (cards.length > 1) ...[
          const SizedBox(height: AppConstants.spacingRow),
          CarouselDots(count: cards.length, current: _current),
        ],
      ],
    );
  }
}
