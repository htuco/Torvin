import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_mobile/features/news/presentation/news_details_screen.dart';

import '../support/fake_api.dart';

Map<String, dynamic> newsJson({int id = 1, String title = 'Radovi na sistemu'}) => {
  'id': id,
  'title': title,
  'content': 'Sistem neće raditi u nedjelju od 02 do 04 sata.',
  'imageUrl': '/news/$id/image?v=1',
  'publishedAt': '2026-11-20T09:15:00Z',
  'isPublished': true,
  'authorName': 'Admin Torvin',
};

void main() {
  FakeApi api(List<Map<String, dynamic>> items) => FakeApi({
    'GET /notifications': (_) => json(200, page([])),
    'GET /news': (_) => json(200, page(items)),
    'GET /news/1': (_) => json(200, newsJson()),
    'GET /news/1/image': (_) => json(404, {'message': 'Slika ne postoji.'}),
  });

  testWidgets('segment News prikazuje listu, a dodir otvara detalje', (tester) async {
    await pumpAt(tester, api([newsJson()]), '/notifications');

    await tester.tap(find.text('Novosti'));
    await tester.pumpAndSettle();
    expect(find.text('Radovi na sistemu'), findsOneWidget);
    expect(find.text('Označi sve').hitTestable(), findsNothing);

    await tester.tap(find.text('Radovi na sistemu'));
    await tester.pumpAndSettle();
    expect(find.byType(NewsDetailsScreen), findsOneWidget);
    expect(find.text('Sistem neće raditi u nedjelju od 02 do 04 sata.'), findsOneWidget);
  });

  testWidgets('bez obavijesti stoji prazno stanje', (tester) async {
    await pumpAt(tester, api([]), '/notifications');

    await tester.tap(find.text('Novosti'));
    await tester.pumpAndSettle();

    expect(find.text('Još nema novosti'), findsOneWidget);
  });
}
