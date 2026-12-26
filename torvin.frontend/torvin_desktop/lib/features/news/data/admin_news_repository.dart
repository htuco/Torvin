import 'package:torvin_core/torvin_core.dart';

import '../../../shared/image_file.dart';

/// Vrijednosti iz forme. `publishedAt` je `null` za objavu odmah i kad se datum objavljene obavijesti ne dira, a
/// `image` kad ostaje stara slika.
typedef NewsDraft = ({String title, String content, DateTime? publishedAt, ImageFile? image});

/// Obavijesti za administratora (`/admin/news`): objavljene i zakazane.
class AdminNewsRepository {
  const AdminNewsRepository(this._api);

  static const int pageSize = 10;

  final ApiClient _api;

  /// Zadnja dodana prva (sort na serveru). `fts` traži po naslovu, a `published` je `null` za sve.
  Future<PagedResult<NewsResponse>> getPage({required int page, bool? published, String fts = ''}) async {
    final json = await _api.get(
      '/admin/news',
      query: {'page': page, 'pageSize': pageSize, 'isPublished': published, 'fts': fts.isEmpty ? null : fts},
    );
    return PagedResult.fromJson(json!, NewsResponse.fromJson);
  }

  /// Broj svih obavijesti za zaglavlje: ukupan broj iz stranice s jednim redom.
  Future<int> count() async {
    final json = await _api.get('/admin/news', query: {'page': 1, 'pageSize': 1});
    return json!['totalCount'] as int;
  }

  Future<NewsResponse> getById(int id) async => NewsResponse.fromJson((await _api.get('/admin/news/$id'))!);

  Future<NewsResponse> create(NewsDraft draft) async =>
      NewsResponse.fromJson((await _api.postForm('/admin/news', fields: _fields(draft), file: _file(draft)))!);

  Future<NewsResponse> update(int id, NewsDraft draft) async =>
      NewsResponse.fromJson((await _api.putForm('/admin/news/$id', fields: _fields(draft), file: _file(draft)))!);

  Future<void> delete(int id) => _api.delete('/admin/news/$id');

  static Map<String, String> _fields(NewsDraft draft) => {
    'title': draft.title,
    'content': draft.content,
    if (draft.publishedAt case final publishedAt?) 'publishedAt': publishedAt.toUtc().toIso8601String(),
  };

  static UploadFile? _file(NewsDraft draft) => switch (draft.image) {
    final image? => UploadFile(
      field: 'image',
      bytes: image.bytes,
      fileName: image.name,
      contentType: image.contentType,
    ),
    null => null,
  };
}
