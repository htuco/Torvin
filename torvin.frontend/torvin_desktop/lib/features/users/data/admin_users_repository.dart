import 'package:torvin_core/torvin_core.dart';

import 'user_response.dart';

/// Korisnici za administratora (`admin/users`). Administratori nisu u listi (filtrira server), a blokiranje i
/// aktivaciju čuva server (`UserStateMachine`), uz audit i email korisniku.
class AdminUsersRepository {
  const AdminUsersRepository(this._api);

  /// Fiksna veličina stranice tabele admina, kao na Poništenjima.
  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji registrovani prvi (sort na serveru). `fts` traži po imenu, prezimenu, korisničkom imenu i emailu.
  Future<PagedResult<UserResponse>> getPage({required int page, UserStatus? status, String fts = ''}) async {
    final json = await _api.get(
      '/admin/users',
      query: {'page': page, 'pageSize': pageSize, 'status': status?.apiName, 'fts': fts.isEmpty ? null : fts},
    );
    return PagedResult.fromJson(json!, UserResponse.fromJson);
  }

  /// Broj korisnika (svih ili u statusu) za zaglavlje: ukupan broj iz stranice s jednim redom, bez posebnog endpointa.
  Future<int> count({UserStatus? status}) async {
    final json = await _api.get('/admin/users', query: {'page': 1, 'pageSize': 1, 'status': status?.apiName});
    return json!['totalCount'] as int;
  }

  Future<UserDetailResponse> getById(int id) async =>
      UserDetailResponse.fromJson((await _api.get('/admin/users/$id'))!);

  /// Vraća osvježen detalj: status Blokiran i blokirane kartice.
  Future<UserDetailResponse> block(int id, {required String reason}) async =>
      UserDetailResponse.fromJson((await _api.post('/admin/users/$id/block', body: {'reason': reason}))!);

  Future<UserDetailResponse> activate(int id) async =>
      UserDetailResponse.fromJson((await _api.post('/admin/users/$id/activate'))!);
}
