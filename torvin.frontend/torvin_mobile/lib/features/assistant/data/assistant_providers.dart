import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../cards/data/card_providers.dart';
import '../../recipients/data/recipient_models.dart';
import '../../recipients/data/recipient_providers.dart';
import 'assistant_models.dart';
import 'assistant_repository.dart';

final assistantRepositoryProvider =
    Provider<AssistantRepository>((ref) => AssistantRepository(ref.watch(apiClientProvider)));

/// Poruke aktivnog razgovora, najnovija prva.
class ChatHistory extends PagedNotifier<ChatMessage> {
  @override
  Future<PagedResult<ChatMessage>> fetchPage(int page) => ref.read(assistantRepositoryProvider).getPage(page: page);
}

final chatHistoryProvider = AsyncNotifierProvider.autoDispose<ChatHistory, PagedList<ChatMessage>>(
  ChatHistory.new,
  retry: noRetry,
);

/// Kartice, transakcije i omiljeni primaoci koje razgovor crta, po ID-u. Jedan poziv za svaku vrstu, bez obzira na broj izvora. Izvori su
/// najnoviji zapisi korisnika, pa su na prvoj stranici; stariji koji nije na njoj ostaje tekstualni red.
final chatCardsProvider = FutureProvider.autoDispose<Map<int, CardResponse>>((ref) async {
  final page = await ref.read(cardsRepositoryProvider).getPage(page: 1);
  return {for (final card in page.items) card.id: card};
}, retry: noRetry);

final chatTransactionsProvider = FutureProvider.autoDispose<Map<int, TransactionResponse>>((ref) async {
  final page = await ref.read(transactionsRepositoryProvider).getPage(page: 1);
  return {for (final transaction in page.items) transaction.id: transaction};
}, retry: noRetry);

/// Sve omiljene (do 100), jer Vin bira prvih po prezimenu, a ne najnovije.
final chatRecipientsProvider = FutureProvider.autoDispose<Map<int, FavoriteRecipientResponse>>((ref) async {
  final page = await ref.read(recipientsRepositoryProvider).favorites(page: 1, pageSize: PagedResult.maxPageSize);
  return {for (final favorite in page.items) favorite.id: favorite};
}, retry: noRetry);
