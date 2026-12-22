import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_users_repository.dart';
import 'user_response.dart';

final adminUsersRepositoryProvider = Provider<AdminUsersRepository>(
  (ref) => AdminUsersRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele korisnika i stranica. Podrazumijevano su svi korisnici.
class UserFilter {
  const UserFilter({this.status, this.fts = '', this.page = 1});

  /// `null` je "Svi statusi".
  final UserStatus? status;
  final String fts;
  final int page;

  /// Bez pretrage i statusa: prazna lista tada znači da korisnika nema, a ne da filter ništa ne nalazi.
  bool get isDefault => status == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
///
/// Nije `autoDispose`, jer dashboard postavi status ("Neverifikovani korisnici") prije nego što otvori ekran, kad
/// ga niko još ne čita. Filter ipak traje samo jednu prijavu: nova prijava ili odjava ga prave iznova.
class UserFilterNotifier extends Notifier<UserFilter> {
  @override
  UserFilter build() {
    ref.watch(authControllerProvider.select((auth) => auth.value?.token));
    return const UserFilter();
  }

  void setStatus(UserStatus? status) => state = UserFilter(status: status, fts: state.fts);

  void setSearch(String fts) => state = UserFilter(status: state.status, fts: fts);

  void goToPage(int page) => state = UserFilter(status: state.status, fts: state.fts, page: page);

  /// "Ukloni filtere": svi statusi, bez pretrage.
  void clear() => state = const UserFilter();

  /// Otvaranje liste s jednim statusom, npr. s dashboarda.
  void show(UserStatus status) => state = UserFilter(status: status);
}

final userFilterProvider = NotifierProvider<UserFilterNotifier, UserFilter>(UserFilterNotifier.new);

/// Jedna stranica tabele za trenutni filter.
class UserList extends AsyncNotifier<PagedResult<UserResponse>> {
  @override
  Future<PagedResult<UserResponse>> build() {
    final filter = ref.watch(userFilterProvider);
    return ref.read(adminUsersRepositoryProvider).getPage(page: filter.page, status: filter.status, fts: filter.fts);
  }

  /// Zamijeni red korisnikom iz osvježenog detalja, da se status promijeni na mjestu. Red ostaje i kad više ne
  /// odgovara filteru, a nestaje pri sljedećem učitavanju.
  void replace(UserResponse user) {
    final page = state.value;
    if (page == null) {
      return;
    }
    state = AsyncData(
      PagedResult(
        items: [for (final item in page.items) item.id == user.id ? user : item],
        totalCount: page.totalCount,
        page: page.page,
        pageSize: page.pageSize,
      ),
    );
  }
}

final userListProvider = AsyncNotifierProvider.autoDispose<UserList, PagedResult<UserResponse>>(
  UserList.new,
  retry: noRetry,
);

/// Brojevi u zaglavlju ekrana: svi korisnici i aktivni, nezavisno od filtera tabele.
final userCountsProvider = FutureProvider.autoDispose<({int total, int active})>((ref) async {
  final repository = ref.read(adminUsersRepositoryProvider);
  final (total, active) = await (repository.count(), repository.count(status: UserStatus.active)).wait;
  return (total: total, active: active);
}, retry: noRetry);

/// Korisnik čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
///
/// Nije `autoDispose`, jer ga drugi ekrani (npr. Anomalije) postave prije nego što se ovaj otvori. Traje jednu prijavu.
class SelectedUser extends Notifier<int?> {
  @override
  int? build() {
    ref.watch(authControllerProvider.select((auth) => auth.value?.token));
    return null;
  }

  void select(int? id) => state = id;
}

final selectedUserProvider = NotifierProvider<SelectedUser, int?>(SelectedUser.new);

/// Detalji jednog korisnika, blokiranje i aktivacija. Server vraća osvježen detalj, pa se panel, red tabele i
/// brojevi u zaglavlju mijenjaju bez ponovnog učitavanja liste.
class UserDetail extends AsyncNotifier<UserDetailResponse> {
  UserDetail(this.id);

  final int id;

  @override
  Future<UserDetailResponse> build() => ref.read(adminUsersRepositoryProvider).getById(id);

  Future<void> block(String reason) async =>
      _changed(await ref.read(adminUsersRepositoryProvider).block(id, reason: reason));

  Future<void> activate() async => _changed(await ref.read(adminUsersRepositoryProvider).activate(id));

  /// Ponovo učita detalj i stranicu tabele, npr. kad je drugi administrator već promijenio status.
  void reload() {
    ref.invalidateSelf();
    ref.invalidate(userListProvider);
    ref.invalidate(userCountsProvider);
  }

  void _changed(UserDetailResponse detail) {
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(detail);
    ref.read(userListProvider.notifier).replace(detail.user);
    ref.invalidate(userCountsProvider);
  }
}

final userDetailProvider = AsyncNotifierProvider.autoDispose.family<UserDetail, UserDetailResponse, int>(
  UserDetail.new,
  retry: noRetry,
);
