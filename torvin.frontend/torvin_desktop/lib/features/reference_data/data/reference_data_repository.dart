import 'package:torvin_core/torvin_core.dart';

import 'reference_item.dart';
import 'reference_kind.dart';

/// CRUD šifarnika. Rute imaju isti oblik, a razlikuju se po putanji i poljima.
class ReferenceDataRepository {
  const ReferenceDataRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji prvi, da se nov zapis odmah vidi na vrhu. `fts` traži po nazivu i kodu.
  Future<PagedResult<ReferenceItem>> getPage(ReferenceKind kind, {required int page, String fts = ''}) async {
    final json = await _api.get(
      kind.path,
      query: {'page': page, 'pageSize': pageSize, 'newestFirst': true, 'fts': fts.isEmpty ? null : fts},
    );
    return PagedResult.fromJson(json!, ReferenceItem.fromJson);
  }

  Future<ReferenceItem> insert(ReferenceKind kind, ReferenceDraft draft) async => ReferenceItem.fromJson(
    (await _api.post(kind.path, body: {if (kind.hasCode) 'code': draft.code, ..._fields(kind, draft)}))!,
  );

  /// Kod se ne šalje, jer je stalan.
  Future<ReferenceItem> update(ReferenceKind kind, int id, ReferenceDraft draft) async =>
      ReferenceItem.fromJson((await _api.put('${kind.path}/$id', body: _fields(kind, draft)))!);

  Future<void> delete(ReferenceKind kind, int id) => _api.delete('${kind.path}/$id');

  static Map<String, Object?> _fields(ReferenceKind kind, ReferenceDraft draft) => {
    'name': draft.name,
    if (kind.hasSymbol) 'symbol': draft.symbol,
    if (kind.hasDescription) 'description': draft.description.isEmpty ? null : draft.description,
  };
}
