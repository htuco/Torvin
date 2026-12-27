import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../cards/data/card_providers.dart';

/// Koji izvod: moja kartica i period. Dani su kalendarski i oba su uključena.
typedef StatementQuery = ({int cardId, DateTime from, DateTime to});

/// Pregled izvoda (`StatementPreviewResponse` na backendu). Stanja i zbirove računa server.
class StatementPreview {
  const StatementPreview({
    required this.count,
    required this.currencyCode,
    required this.incoming,
    required this.outgoing,
    required this.net,
    required this.openingBalance,
    required this.closingBalance,
  });

  factory StatementPreview.fromJson(Map<String, dynamic> json) => StatementPreview(
    count: json['count'] as int,
    currencyCode: json['currencyCode'] as String,
    incoming: json['incoming'] as num,
    outgoing: json['outgoing'] as num,
    net: json['net'] as num,
    openingBalance: json['openingBalance'] as num,
    closingBalance: json['closingBalance'] as num,
  );

  final int count;
  final String currencyCode;
  final num incoming;
  final num outgoing;
  final num net;
  final num openingBalance;
  final num closingBalance;
}

/// Pozivi `/statements/*`. Vlasnika server uzima iz tokena, pa tuđa kartica daje 404.
class StatementsRepository {
  const StatementsRepository(this._api);

  final ApiClient _api;

  Future<StatementPreview> preview(StatementQuery query) async =>
      StatementPreview.fromJson((await _api.get('/statements/preview', query: _parameters(query)))!);

  Future<DownloadedFile> pdf(StatementQuery query) => _api.download('/statements/pdf', query: _parameters(query));

  static Map<String, Object?> _parameters(StatementQuery query) => {
    'cardId': query.cardId,
    'from': DateFormatter.apiDate(query.from),
    'to': DateFormatter.apiDate(query.to),
  };
}

final statementsRepositoryProvider = Provider<StatementsRepository>(
  (ref) => StatementsRepository(ref.watch(apiClientProvider)),
);

/// Sve moje kartice, a ne samo prva stranica ni samo aktivne: izvod treba i za blokiranu ili zatvorenu.
final statementCardsProvider = FutureProvider.autoDispose<List<CardResponse>>((ref) async {
  final repository = ref.read(cardsRepositoryProvider);
  final cards = <CardResponse>[];
  for (var number = 1; ; number++) {
    final page = await repository.getPage(page: number);
    cards.addAll(page.items);
    if (page.items.isEmpty || cards.length >= page.totalCount) {
      return cards;
    }
  }
}, retry: noRetry);

final statementPreviewProvider = FutureProvider.autoDispose.family<StatementPreview, StatementQuery>(
  (ref, query) => ref.read(statementsRepositoryProvider).preview(query),
  retry: noRetry,
);

/// Šta se s preuzetim PDF-om radi na uređaju: snimanje, dijeljenje i ispis kroz sistemske dijaloge. Svaka metoda vraća
/// `false` kad korisnik zatvori dijalog.
class StatementFiles {
  const StatementFiles();

  Future<bool> save(DownloadedFile file, String fileName) async =>
      await FilePicker.saveFile(fileName: fileName, bytes: file.bytes, mimeType: 'application/pdf') != null;

  Future<bool> share(DownloadedFile file, String fileName) => Printing.sharePdf(bytes: file.bytes, filename: fileName);

  Future<bool> printPdf(DownloadedFile file, String fileName) => Printing.layoutPdf(
    name: fileName,
    format: PdfPageFormat.a4.landscape,
    // PDF je gotov sa servera, pa se ne pravi ponovo za izabrani papir
    dynamicLayout: false,
    onLayout: (_) => file.bytes,
  );
}

/// Iza providera, jer u testu nema sistemskih dijaloga.
final statementFilesProvider = Provider<StatementFiles>((ref) => const StatementFiles());
