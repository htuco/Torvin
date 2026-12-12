import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'reversals_repository.dart';

final reversalsRepositoryProvider = Provider<ReversalsRepository>(
  (ref) => ReversalsRepository(ref.watch(apiClientProvider)),
);

/// Zadnji zahtjev za poništenje jedne moje transakcije, za sekciju poništenja u detaljima transakcije.
final reversalForTransactionProvider = FutureProvider.autoDispose.family<ReversalRequestResponse?, int>(
  (ref, transactionId) => ref.read(reversalsRepositoryProvider).forTransaction(transactionId),
  retry: noRetry,
);
