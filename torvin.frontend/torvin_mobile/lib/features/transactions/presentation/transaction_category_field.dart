import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../budget/data/budget_providers.dart';
import '../../cards/data/card_providers.dart';
import '../data/transaction_providers.dart';

/// Kategorija moje poslane transakcije koja je trošak (prenos, plaćen zahtjev, trajni nalog), za mjesečni budžet.
/// Izbor se snima odmah, bez dugmeta i potvrde, jer ne pomjera novac i može se promijeniti.
class TransactionCategoryField extends ConsumerStatefulWidget {
  const TransactionCategoryField({super.key, required this.transaction});

  final TransactionResponse transaction;

  /// Isto pravilo kao `BudgetMath.Spending` na serveru: moja izvršena transakcija tipa troška. Neuspjela i poništena
  /// nisu trošak, pa im kategorija ne bi ulazila u budžet.
  static bool appliesTo(TransactionResponse transaction) =>
      transaction.direction == TransactionDirection.sent &&
      transaction.isCompleted &&
      const [
        TransactionTypeCodes.transfer,
        TransactionTypeCodes.moneyRequest,
        TransactionTypeCodes.standingOrder,
      ].contains(transaction.transactionTypeCode);

  @override
  ConsumerState<TransactionCategoryField> createState() => _TransactionCategoryFieldState();
}

class _TransactionCategoryFieldState extends ConsumerState<TransactionCategoryField> {
  bool _busy = false;

  /// Polje se gradi iznova (novi ključ) i poslije greške, da pokaže kategoriju koju server ima.
  int _attempt = 0;

  Future<void> _save(int? categoryId) async {
    final transaction = widget.transaction;
    if (categoryId == transaction.transactionCategoryId) {
      return;
    }

    setState(() => _busy = true);
    try {
      final saved = await ref.read(transactionsRepositoryProvider).setCategory(transaction.id, categoryId: categoryId);
      if (!mounted) {
        return;
      }
      ref.invalidate(transactionProvider(transaction.id));
      ref.invalidate(transactionHistoryProvider);
      refreshBudgets(ref);
      showTorvinSnackBar(
        context,
        saved.transactionCategoryName == null
            ? 'Kategorija je uklonjena.'
            : 'Kategorija „${saved.transactionCategoryName}” je sačuvana.',
      );
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
        setState(() => _attempt++);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(transactionCategoriesProvider);
    return switch (categories) {
      AsyncData(value: final list) => TorvinDropdownField<int?>(
        key: ValueKey((widget.transaction.transactionCategoryId, _attempt)),
        label: 'Kategorija',
        helper: 'Trošak s kategorijom ulazi u mjesečni budžet.',
        initialValue: widget.transaction.transactionCategoryId,
        enabled: !_busy,
        items: [
          const DropdownMenuItem(value: null, child: Text('Bez kategorije')),
          for (final category in list) DropdownMenuItem(value: category.id, child: Text(category.name)),
        ],
        onChanged: _save,
      ),
      AsyncError(:final error) when !categories.isLoading => ErrorState(
        title: 'Kategorije se nisu učitale',
        message: ApiException.messageOf(error),
        onRetry: () => ref.invalidate(transactionCategoriesProvider),
      ),
      _ => const SkeletonBlock(),
    };
  }
}
