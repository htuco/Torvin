import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/amount_field.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../cards/data/card_providers.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../data/budget_providers.dart';
import '../data/budget_response.dart';

/// Novi budžet za izabrani mjesec ([month]) ili izmjena limita postojećeg ([budgetId]). Potrošnja se broji s mojih
/// kartica u valuti budžeta, pa se valuta bira među valutama mojih aktivnih kartica, a bez aktivne kartice novi budžet
/// se ne otvara (upute §6). Kategorija, valuta i mjesec se pri izmjeni ne mijenjaju, kao `BudgetUpdateRequest`.
class BudgetFormScreen extends ConsumerWidget {
  const BudgetFormScreen({super.key, this.month, this.budgetId}) : assert((month == null) != (budgetId == null));

  final BudgetMonth? month;
  final int? budgetId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao forma cilja štednje.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetId = this.budgetId;
    return Scaffold(
      appBar: AppBar(title: Text(budgetId == null ? 'Novi budžet' : 'Izmjena budžeta')),
      body: budgetId == null ? _NewBudget(month: month!) : _EditBudget(budgetId: budgetId),
    );
  }
}

Widget _loadError(Object error, VoidCallback onRetry) =>
    ErrorState.screen(title: 'Forma se nije učitala', message: ApiException.messageOf(error), onRetry: onRetry);

/// Novi budžet: aktivne kartice, valute i kategorije se traže paralelno.
class _NewBudget extends ConsumerWidget {
  const _NewBudget({required this.month});

  final BudgetMonth month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(activeCardsProvider);
    final currencies = ref.watch(currenciesProvider);
    final categories = ref.watch(transactionCategoriesProvider);
    final limitReached =
        (cards.value?.isEmpty ?? false) && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;

    void retry() {
      ref.invalidate(activeCardsProvider);
      ref.invalidate(currenciesProvider);
      ref.invalidate(transactionCategoriesProvider);
    }

    return switch ((cards, currencies, categories)) {
      (AsyncError(:final error), _, _) when !cards.isLoading => _loadError(error, retry),
      (_, AsyncError(:final error), _) when !currencies.isLoading => _loadError(error, retry),
      (_, _, AsyncError(:final error)) when !categories.isLoading => _loadError(error, retry),
      // Šifarnik kategorija uređuje admin, pa može biti prazan; korisnik tu ništa ne može, pa nema akcije
      (_, _, AsyncData(value: final categoryList)) when categoryList.isEmpty => EmptyState.screen(
        icon: LucideIcons.tag,
        title: 'Nema kategorija',
        message: 'Budžet se postavlja po kategoriji troška, a kategorije dodaje administrator. Pokušajte kasnije.',
      ),
      (AsyncData(value: final cardList), _, _) when cardList.isEmpty => EmptyState.screen(
        icon: LucideIcons.chartPie,
        title: 'Za budžet je potrebna kartica',
        message: 'Budžet broji troškove s vaših kartica. Dodajte karticu ili aktivirajte postojeću.',
        actionLabel: 'Dodaj virtuelnu karticu',
        actionIcon: LucideIcons.plus,
        onAction: limitReached ? null : () => context.push(AppRoutes.newCard),
        actionNote: limitReached ? tooManyCardsMessage : null,
      ),
      (AsyncData(value: final cardList), AsyncData(value: final currencyList), AsyncData(value: final categoryList)) =>
        _BudgetForm(
          month: month,
          categories: categoryList,
          // Valute mojih aktivnih kartica, redom iz šifarnika
          currencies: [
            for (final currency in currencyList)
              if (cardList.any((card) => card.currencyCode == currency.code)) currency,
          ],
          defaultCurrencyCode: (cardList.where((card) => card.isDefault).firstOrNull ?? cardList.first).currencyCode,
        ),
      _ => const SkeletonList(padding: BudgetFormScreen.padding),
    };
  }
}

class _EditBudget extends ConsumerWidget {
  const _EditBudget({required this.budgetId});

  final int budgetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(budgetProvider(budgetId))
      .when(
        loading: () => const SkeletonList(padding: BudgetFormScreen.padding),
        error: (error, _) => _loadError(error, () => ref.invalidate(budgetProvider(budgetId))),
        data: (budget) => _BudgetForm(month: (year: budget.year, month: budget.month), budget: budget),
      );
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({
    required this.month,
    this.budget,
    this.categories = const [],
    this.currencies = const [],
    this.defaultCurrencyCode,
  });

  final BudgetMonth month;

  /// Budžet koji se mijenja, a `null` je novi budžet.
  final BudgetResponse? budget;
  final List<TransactionCategoryResponse> categories;
  final List<CurrencyResponse> currencies;
  final String? defaultCurrencyCode;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> with ApiFormState<_BudgetForm>, UnsavedInput {
  final _limit = TextEditingController();
  final _month = TextEditingController();
  final _category = TextEditingController();
  final _currencyName = TextEditingController();

  int? _categoryId;
  int? _currencyId;
  bool _deleting = false;

  String get _currencyCode =>
      widget.budget?.currencyCode ?? widget.currencies.firstWhere((currency) => currency.id == _currencyId).code;

  @override
  void initState() {
    super.initState();
    _month.text = DateFormatter.monthYear(widget.month.year, widget.month.month);
    final budget = widget.budget;
    if (budget == null) {
      final currencies = widget.currencies;
      _currencyId = (currencies.where((c) => c.code == widget.defaultCurrencyCode).firstOrNull ?? currencies.first).id;
    } else {
      _limit.text = MoneyFormatter.amountText(budget.limitAmount);
      _category.text = budget.categoryName;
      _currencyName.text = budget.currencyCode;
    }
  }

  @override
  void dispose() {
    _limit.dispose();
    _month.dispose();
    _category.dispose();
    _currencyName.dispose();
    super.dispose();
  }

  /// Budžet ne pomjera novac, pa ide bez potvrde. Poslije snimanja forma se vraća na listu mjeseca.
  Future<void> _save() => _deleting
      ? Future.value()
      : submit(() async {
          final repository = ref.read(budgetRepositoryProvider);
          final cents = MoneyFormatter.parseCents(_limit.text)!;
          final budget = widget.budget;
          final saved = budget == null
              ? await repository.create(
                  categoryId: _categoryId!,
                  currencyId: _currencyId!,
                  year: widget.month.year,
                  month: widget.month.month,
                  limitCents: cents,
                )
              : await repository.update(budget.id, limitCents: cents);
          if (!mounted) {
            return;
          }

          refreshBudgets(ref);
          showTorvinSnackBar(
            context,
            budget == null
                ? 'Budžet „${saved.categoryName}” je postavljen.'
                : 'Budžet „${saved.categoryName}” je izmijenjen.',
          );
          context.pop();
        });

  /// Brisanje je nepovratno, pa ide potvrda (upute §6). Troškovi ostaju, nestaje samo limit.
  Future<void> _delete(BudgetResponse budget) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.trash2,
      destructive: true,
      title: 'Obrisati budžet „${budget.categoryName}”?',
      message: 'Limit za ${_month.text} nestaje. Transakcije i njihove kategorije ostaju.',
      confirmLabel: 'Obriši budžet',
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _deleting = true);
    try {
      await ref.read(budgetRepositoryProvider).delete(budget.id);
      if (mounted) {
        showTorvinSnackBar(context, 'Budžet „${budget.categoryName}” je obrisan.');
        context.pop();
        // Obrisan budžet se ne traži ponovo (404 dok ekran odlazi), nego samo liste i Početna
        ref.invalidate(budgetListProvider);
        ref.invalidate(dashboardProvider);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  @override
  Object get input => (_limit.text, _categoryId, _currencyId);

  @override
  bool get exitBlocked => busy || _deleting;

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    const padding = BudgetFormScreen.padding;
    final budget = widget.budget;
    const gap = SizedBox(height: AppConstants.spacingMD);
    const fixedHelper = 'Za drugu kategoriju, valutu ili mjesec napravite novi budžet.';

    // "Sačuvaj" je na dnu ekrana kad forma ne puni ekran, kao forma cilja štednje
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Godinu i mjesec bira lista, a server ih ipak provjerava
                  TorvinTextField(
                    controller: _month,
                    label: 'Mjesec',
                    enabled: false,
                    forceErrorText: serverError('month') ?? serverError('year'),
                  ),
                  gap,
                  if (budget != null)
                    TorvinTextField(controller: _category, label: 'Kategorija', enabled: false)
                  else
                    TorvinDropdownField<int>(
                      label: 'Kategorija',
                      hint: 'Izaberite kategoriju',
                      initialValue: _categoryId,
                      items: [
                        for (final category in widget.categories)
                          DropdownMenuItem(value: category.id, child: Text(category.name)),
                      ],
                      forceErrorText: serverError('transactionCategoryId'),
                      validator: (value) => value == null ? 'Kategorija je obavezna.' : null,
                      onChanged: (value) {
                        setState(() => _categoryId = value);
                        clearServerError('transactionCategoryId');
                      },
                    ),
                  gap,
                  AmountCardField(
                    controller: _limit,
                    label: 'Mjesečni limit',
                    currency: _currencyCode,
                    forceErrorText: serverError('limitAmount'),
                    onChanged: (_) => clearServerError('limitAmount'),
                    validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
                  ),
                  gap,
                  if (budget != null)
                    TorvinTextField(controller: _currencyName, label: 'Valuta', enabled: false, helper: fixedHelper)
                  else
                    TorvinDropdownField<int>(
                      label: 'Valuta',
                      helper: 'Broje se troškovi s vaših kartica u ovoj valuti.',
                      initialValue: _currencyId,
                      items: [
                        for (final currency in widget.currencies)
                          DropdownMenuItem(value: currency.id, child: Text('${currency.code} · ${currency.name}')),
                      ],
                      forceErrorText: serverError('currencyId'),
                      validator: (value) => value == null ? 'Valuta je obavezna.' : null,
                      onChanged: (value) {
                        setState(() => _currencyId = value);
                        clearServerError('currencyId');
                      },
                    ),
                  if (apiError != null) ...[
                    const SizedBox(height: AppConstants.spacingSM),
                    FormErrorText(apiError?.message),
                  ],
                ],
              ),
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: padding.copyWith(top: AppConstants.spacingMD).withBottomInset(context),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SubmitButton(
                  label: budget == null ? 'Sačuvaj budžet' : 'Sačuvaj izmjene',
                  icon: LucideIcons.check,
                  iconAlignment: IconAlignment.start,
                  busy: busy,
                  onPressed: _save,
                ),
                if (budget != null) ...[
                  const SizedBox(height: AppConstants.spacingSM),
                  // Tekstualno dugme 44 ispod, kao "Obriši cilj"
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: busy || _deleting ? null : () => _delete(budget),
                    icon: const Icon(LucideIcons.trash2, size: AppConstants.iconSize),
                    label: const Text('Obriši budžet'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
