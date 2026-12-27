import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../../shared/panel_pager.dart';
import '../../audit/data/audit_labels.dart';
import '../../audit/data/admin_audit_repository.dart';
import '../../transactions/data/transaction_providers.dart';
import 'admin_cards_repository.dart';

final adminCardsRepositoryProvider = Provider<AdminCardsRepository>(
  (ref) => AdminCardsRepository(ref.watch(apiClientProvider)),
);

/// Šifarnici za filtere i za izbor novog statusa.
final cardStatusesProvider = FutureProvider.autoDispose<List<CardStatusResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).cardStatuses(),
  retry: noRetry,
);

final cardTypesProvider = FutureProvider.autoDispose<List<CardTypeResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).cardTypes(),
  retry: noRetry,
);

/// Filteri tabele kartica i stranica. Podrazumijevano su sve kartice.
class CardFilter {
  const CardFilter({this.status = allStatuses, this.typeId, this.fts = '', this.page = 1});

  static const CardStatusChoice allStatuses = (statusId: null, reported: false);
  static const CardStatusChoice reported = (statusId: null, reported: true);

  final CardStatusChoice status;

  /// `null` je "Svi tipovi".
  final int? typeId;
  final String fts;
  final int page;

  /// Bez filtera: prazna lista tada znači da kartica nema, a ne da filter ništa ne nalazi.
  bool get isDefault => status == allStatuses && typeId == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
///
/// Nije `autoDispose`, jer dashboard postavi prijavljene kartice prije nego što otvori ekran. Filter traje jednu
/// prijavu, kao filter korisnika.
class CardFilterNotifier extends Notifier<CardFilter> {
  @override
  CardFilter build() {
    ref.watch(signInCountProvider);
    return const CardFilter();
  }

  void setStatus(CardStatusChoice status) => state = CardFilter(status: status, typeId: state.typeId, fts: state.fts);

  void setType(int? typeId) => state = CardFilter(status: state.status, typeId: typeId, fts: state.fts);

  void setSearch(String fts) => state = CardFilter(status: state.status, typeId: state.typeId, fts: fts);

  void goToPage(int page) => state = CardFilter(status: state.status, typeId: state.typeId, fts: state.fts, page: page);

  void clear() => state = const CardFilter();

  /// Izgubljene i ukradene kartice, s dashboarda.
  void showReported() => state = const CardFilter(status: CardFilter.reported);
}

final cardFilterProvider = NotifierProvider<CardFilterNotifier, CardFilter>(CardFilterNotifier.new);

/// Jedna stranica tabele za trenutni filter.
class CardList extends AsyncNotifier<PagedResult<CardResponse>> {
  @override
  Future<PagedResult<CardResponse>> build() {
    final filter = ref.watch(cardFilterProvider);
    return ref
        .read(adminCardsRepositoryProvider)
        .getPage(page: filter.page, status: filter.status, typeId: filter.typeId, fts: filter.fts);
  }

  /// Zamijeni red karticom s novim statusom. Red ostaje i kad više ne odgovara filteru, a nestaje pri sljedećem
  /// učitavanju.
  void replace(CardResponse card) {
    final page = state.value;
    if (page == null) {
      return;
    }
    state = AsyncData(
      PagedResult(
        items: [for (final item in page.items) item.id == card.id ? card : item],
        totalCount: page.totalCount,
        page: page.page,
        pageSize: page.pageSize,
      ),
    );
  }
}

final cardListProvider = AsyncNotifierProvider.autoDispose<CardList, PagedResult<CardResponse>>(
  CardList.new,
  retry: noRetry,
);

/// Broj svih kartica u zaglavlju, nezavisno od filtera.
final cardCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminCardsRepositoryProvider).count(),
  retry: noRetry,
);

/// Kartica čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
///
/// Nije `autoDispose`, jer je Anomalije postave prije nego što se ovaj ekran otvori. Traje jednu prijavu.
class SelectedCard extends Notifier<int?> {
  @override
  int? build() {
    ref.watch(signInCountProvider);
    return null;
  }

  void select(int? id) => state = id;
}

final selectedCardProvider = NotifierProvider<SelectedCard, int?>(SelectedCard.new);

/// Detalji jedne kartice i promjena statusa. Server vraća karticu s novim statusom, pa se panel i red tabele
/// mijenjaju bez ponovnog učitavanja liste, a historija se čita ponovo.
class CardDetail extends AsyncNotifier<CardResponse> {
  CardDetail(this.id);

  final int id;

  @override
  Future<CardResponse> build() => ref.read(adminCardsRepositoryProvider).getById(id);

  Future<void> changeStatus({required int statusId, required String reason}) async {
    final card = await ref.read(adminCardsRepositoryProvider).changeStatus(id, statusId: statusId, reason: reason);
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(card);
    ref.read(cardListProvider.notifier).replace(card);
    ref.invalidate(cardHistoryProvider);
  }

  Future<void> topUp({required int amountCents, required String reason}) async {
    await ref.read(adminCardsRepositoryProvider).topUp(id, amountCents: amountCents, reason: reason);
    if (ref.mounted) {
      reload();
      ref.invalidate(cardTransactionsProvider);
    }
  }

  /// Ponovo učita karticu, tabelu i historiju, npr. kad je drugi administrator već promijenio status.
  void reload() {
    ref.invalidateSelf();
    ref.invalidate(cardListProvider);
    ref.invalidate(cardHistoryProvider);
  }
}

final cardDetailProvider = AsyncNotifierProvider.autoDispose.family<CardDetail, CardResponse, int>(
  CardDetail.new,
  retry: noRetry,
);

/// Stranica kratke liste u panelu kartice.
typedef CardPageKey = ({int cardId, int page});

final cardTransactionsProvider = FutureProvider.autoDispose.family<PagedResult<AdminTransactionResponse>, CardPageKey>(
  (ref, key) => ref
      .read(adminTransactionsRepositoryProvider)
      .getForCard(key.cardId, page: key.page, pageSize: PanelPager.pageSize),
  retry: noRetry,
);

/// Jedna promjena statusa kartice, s nazivima iz šifarnika umjesto kodova iz audit traga.
class CardStatusChange {
  const CardStatusChange({
    required this.action,
    required this.from,
    required this.to,
    required this.description,
    required this.actor,
    required this.createdAt,
    this.isActorSystemAdmin = false,
    this.isSystem = false,
    this.actorPhotoKey,
  });

  /// Naziv akcije, za zapis koji ne mijenja status (primarna kartica).
  final String action;

  /// `null` kad zapis nema stari status.
  final String? from;
  final String? to;
  final String? description;
  final String actor;
  final DateTime createdAt;
  final bool isActorSystemAdmin;

  /// Promjenu je uradio sistem (istek), pa nema osobe ni slike.
  final bool isSystem;
  final String? actorPhotoKey;
}

/// Historija statusa je u audit tragu, u kojem su kodovi statusa.
final cardHistoryProvider = FutureProvider.autoDispose.family<PagedResult<CardStatusChange>, CardPageKey>((
  ref,
  key,
) async {
  final repository = ref.read(adminAuditRepositoryProvider);
  final statusesLoad = ref.watch(cardStatusesProvider.future);
  final logsLoad = repository.getForCard(key.cardId, page: key.page, pageSize: PanelPager.pageSize);
  // `Future.wait` baci samu grešku servera, a `.wait` nad zapisom bi je umotao pa bi se poruka izgubila
  await Future.wait([statusesLoad, logsLoad]);
  final (statuses, logs) = (await statusesLoad, await logsLoad);
  final names = {for (final status in statuses) status.code: status.name};
  return PagedResult(
    items: [
      for (final log in logs.items)
        CardStatusChange(
          action: AuditLabels.actions[log.action] ?? log.action,
          from: names[log.oldValues['Status']],
          to: names[log.newValues['Status']],
          description: log.description,
          actor: log.actor,
          createdAt: log.createdAt,
          isActorSystemAdmin: log.isActorSystemAdmin,
          isSystem: log.isSystem,
          actorPhotoKey: log.actorPhotoKey,
        ),
    ],
    totalCount: logs.totalCount,
    page: logs.page,
    pageSize: logs.pageSize,
  );
}, retry: noRetry);
