import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../assistant/data/assistant_providers.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../../statements/data/statement_providers.dart';
import '../../transactions/data/transactions_repository.dart';
import 'card_movement.dart';
import 'cards_repository.dart';

final cardsRepositoryProvider = Provider<CardsRepository>((ref) => CardsRepository(ref.watch(apiClientProvider)));

final transactionsRepositoryProvider =
    Provider<TransactionsRepository>((ref) => TransactionsRepository(ref.watch(apiClientProvider)));

// Podaci prijavljenog korisnika su `autoDispose`: kad nijedan ekran ne prikazuje karticu (npr. poslije odjave),
// stanje se odbaci, pa sljedeći korisnik na istom uređaju nikad ne vidi tuđe kartice iz keša

/// Filteri liste kartica. `null` znači da filter nije izabran.
typedef CardFilter = ({int? statusId, int? typeId, int? currencyId});

/// Lista bez filtera.
const CardFilter noCardFilter = (statusId: null, typeId: null, currencyId: null);

/// Moje kartice, najnovija prva.
class CardList extends PagedNotifier<CardResponse> {
  CardList(this.filter);

  final CardFilter filter;

  @override
  Future<PagedResult<CardResponse>> fetchPage(int page) => ref.read(cardsRepositoryProvider).getPage(
    page: page,
    cardStatusId: filter.statusId,
    cardTypeId: filter.typeId,
    currencyId: filter.currencyId,
  );
}

final cardListProvider = AsyncNotifierProvider.autoDispose.family<CardList, PagedList<CardResponse>, CardFilter>(
  CardList.new,
  retry: noRetry,
);

final cardProvider = FutureProvider.autoDispose.family<CardResponse, int>(
  (ref, id) => ref.read(cardsRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Zadnje tri promjene na kartici, transakcije i štednja zajedno, za detalje kartice.
final cardMovementsProvider = FutureProvider.autoDispose.family<List<CardMovement>, int>(
  (ref, cardId) => ref.read(cardsRepositoryProvider).latestMovements(cardId, count: 3),
  retry: noRetry,
);

final cardStatusesProvider = FutureProvider<List<CardStatusResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).cardStatuses(),
  retry: noRetry,
);

final cardTypesProvider = FutureProvider<List<CardTypeResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).cardTypes(),
  retry: noRetry,
);

final currenciesProvider = FutureProvider<List<CurrencyResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).currencies(),
  retry: noRetry,
);

/// Koji kod: kartica i opcioni iznos u feninzima.
typedef ReceiveCodeRequest = ({int cardId, int? amountCents});

/// Sat telefona. Test ga zamijeni svojim, da provjeri istek.
final nowProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Dijeljenje slike koda kroz sistemski izbor aplikacija.
class ReceiveCodeSharing {
  const ReceiveCodeSharing();

  Future<void> share(Uint8List png) => SharePlus.instance.share(
    ShareParams(files: [XFile.fromData(png, mimeType: 'image/png')], fileNameOverrides: const ['torvin-qr.png']),
  );
}

final receiveCodeSharingProvider = Provider<ReceiveCodeSharing>((_) => const ReceiveCodeSharing());

/// Kod za QR. Pri svakom otvaranju ekrana se pravi novi, jer stari ističe za 15 minuta.
final receiveCodeProvider = FutureProvider.autoDispose.family<ReceiveCode, ReceiveCodeRequest>(
  (ref, request) =>
      ref
      .read(cardsRepositoryProvider)
      .receiveCode(request.cardId, requestedAt: ref.read(nowProvider)(), amountCents: request.amountCents),
  retry: noRetry,
);

/// Moje aktivne kartice, jedine s kojih se može slati novac. Otvorenih kartica je najviše 5, pa je dovoljna prva
/// stranica.
final activeCardsProvider = FutureProvider.autoDispose<List<CardResponse>>((ref) async {
  final statuses = await ref.watch(cardStatusesProvider.future);
  final active = statuses.firstWhere((status) => status.code == CardStatusCodes.active);
  final page = await ref.read(cardsRepositoryProvider).getPage(page: 1, cardStatusId: active.id);
  return page.items;
}, retry: noRetry);

/// Najviše kartica koje nisu zatvorene, prijavljene ni istekle. Isto kao `CardService.MaxOpenCards` na backendu, koji ovo i
/// provjerava.
const int maxOpenCards = 5;
const String tooManyCardsMessage = 'Možete imati najviše $maxOpenCards kartica koje nisu zatvorene, prijavljene ni istekle.';

/// Broj kartica na čekanju, aktivnih i blokiranih, iz tri paralelna poziva (`totalCount` svakog statusa).
final openCardCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final statuses = await ref.watch(cardStatusesProvider.future);
  const open = {CardStatusCodes.pending, CardStatusCodes.active, CardStatusCodes.blocked};
  final repository = ref.read(cardsRepositoryProvider);
  final counts = await Future.wait([
    for (final status in statuses.where((s) => open.contains(s.code))) repository.countByStatus(status.id),
  ]);
  return counts.fold<int>(0, (sum, count) => sum + count);
}, retry: noRetry);

/// Poslije svake promjene kartice ili balansa: lista (svi filteri), aktivne kartice, broj otvorenih, Početna (balans,
/// karusel, zadnje transakcije), kartice i transakcije u razgovoru s Vinom i, kad je data, ta kartica s historijom.
void refreshCards(WidgetRef ref, {int? cardId}) {
  ref.invalidate(cardListProvider);
  ref.invalidate(activeCardsProvider);
  ref.invalidate(openCardCountProvider);
  ref.invalidate(dashboardProvider);
  ref.invalidate(chatCardsProvider);
  ref.invalidate(chatTransactionsProvider);
  // Otvoren izvod čita nove kartice i stanja
  ref.invalidate(statementCardsProvider);
  ref.invalidate(statementPreviewProvider);
  if (cardId != null) {
    ref.invalidate(cardProvider(cardId));
    ref.invalidate(cardMovementsProvider);
  }
}
