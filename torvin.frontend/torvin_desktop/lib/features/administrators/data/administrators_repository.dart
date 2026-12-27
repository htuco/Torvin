import 'package:torvin_core/torvin_core.dart';

import 'administrator_response.dart';

/// Upravljanje administratorima (`system/administrators`), samo za administratora sistema.
class AdministratorsRepository {
  const AdministratorsRepository(this._api);

  static const int pageSize = 10;
  static const String _path = '/system/administrators';

  final ApiClient _api;

  /// Najnoviji prvi (sort na serveru). `fts` traži po imenu, korisničkom imenu i emailu.
  Future<PagedResult<AdministratorResponse>> getPage({required int page, bool? isActive, String fts = ''}) async {
    final json = await _api.get(
      _path,
      query: {'page': page, 'pageSize': pageSize, 'isActive': isActive, 'fts': fts.isEmpty ? null : fts},
    );
    return PagedResult.fromJson(json!, AdministratorResponse.fromJson);
  }

  Future<int> count() async => (await _api.get(_path, query: {'page': 1, 'pageSize': 1}))!['totalCount'] as int;

  Future<AdministratorPasswordResponse> create(AdministratorDraft draft) async =>
      AdministratorPasswordResponse.fromJson(
        (await _api.post(
          _path,
          body: {
            'firstName': draft.firstName,
            'lastName': draft.lastName,
            'username': draft.username,
            'email': draft.email,
          },
        ))!,
      );

  Future<AdministratorPasswordResponse> resetPassword(int id) async =>
      AdministratorPasswordResponse.fromJson((await _api.post('$_path/$id/password'))!);

  Future<void> deactivate(int id, {required String reason}) =>
      _api.post('$_path/$id/deactivate', body: {'reason': reason});

  Future<void> activate(int id) => _api.post('$_path/$id/activate');
}
