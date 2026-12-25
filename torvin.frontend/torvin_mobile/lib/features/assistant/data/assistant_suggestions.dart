import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ponuđena pitanja za prazan razgovor: veći skup, a prikazuju se po tri i pri svakom otvaranju sljedeća.
class AssistantSuggestions {
  /// Samo pitanja koja Vin pokriva: teme iz njegove upute i podaci o karticama, transakcijama i omiljenima.
  static const List<String> all = [
    'Zašto je transakcija na čekanju?',
    'Kako da blokiram karticu?',
    'Kako da resetujem lozinku?',
    'Kako da pošaljem novac?',
    'Šta ako izgubim karticu?',
    'Kako da poništim transakciju?',
    'Koje su moje kartice?',
    'Koje su moje zadnje transakcije?',
    'Ko su moji omiljeni primaoci?',
  ];

  static const int shown = 3;

  int _next = 0;

  List<String> next() {
    final page = [for (var i = 0; i < shown; i++) all[(_next + i) % all.length]];
    _next = (_next + shown) % all.length;
    return page;
  }
}

final assistantSuggestionsProvider = Provider<AssistantSuggestions>((ref) => AssistantSuggestions());
