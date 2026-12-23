/// "1 aktivan", "3 aktivna", "5 aktivnih" (pločica u Uslugama). Oblik zavisi od zadnje cifre, a 11–14 su uvijek
/// "aktivnih".
String activeOrdersLabel(int count) {
  final lastTwo = count % 100;
  final last = count % 10;
  final word = switch (last) {
    _ when lastTwo >= 11 && lastTwo <= 14 => 'aktivnih',
    1 => 'aktivan',
    2 || 3 || 4 => 'aktivna',
    _ => 'aktivnih',
  };
  return '$count $word';
}
