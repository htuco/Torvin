import 'package:torvin_core/torvin_core.dart';

import 'assistant_models.dart';

/// Pozivi `/assistant/*`. Server uzima korisnika iz tokena.
class AssistantRepository {
  const AssistantRepository(this._api);

  final ApiClient _api;

  /// Najnovija poruka je prva (sort na serveru).
  Future<PagedResult<ChatMessage>> getPage({required int page}) async {
    final json = await _api.get('/assistant/messages', query: {'page': page, 'pageSize': PagedNotifier.pageSize});
    return PagedResult.fromJson(json!, ChatMessage.fromJson);
  }

  /// Odgovor se ne vraća odavde: pitanje i odgovor se poslije čitaju iz historije.
  Future<void> ask(String question) async =>
      _api.post('/assistant/messages', body: {'question': question}, limit: ApiClient.assistantTimeout);

  Future<void> closeConversation() async => _api.delete('/assistant/conversation');
}
