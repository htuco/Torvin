import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/amount_field.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../cards/data/card_providers.dart';
import '../data/savings_goal_response.dart';
import '../data/savings_providers.dart';

/// Novi cilj ili izmjena postojećeg ([goalId]). Uplate i povlačenja idu samo s kartica u valuti cilja, pa se valuta
/// bira među valutama mojih aktivnih kartica, a bez aktivne kartice novi cilj se ne otvara (upute §6). Valuta se pri
/// izmjeni ne mijenja, kao `SavingsGoalUpdateRequest`.
class SavingsGoalFormScreen extends ConsumerWidget {
  const SavingsGoalFormScreen({super.key, this.goalId});

  final int? goalId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao forma slanja (1k).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalId = this.goalId;
    return Scaffold(
      appBar: AppBar(title: Text(goalId == null ? 'Novi cilj' : 'Izmjena cilja')),
      body: goalId == null ? const _NewGoal() : _EditGoal(goalId: goalId),
    );
  }
}

Widget _loadError(Object error, VoidCallback onRetry) =>
    ErrorState.screen(title: 'Forma se nije učitala', message: ApiException.messageOf(error), onRetry: onRetry);

/// Novi cilj: aktivne kartice i valute se traže paralelno.
class _NewGoal extends ConsumerWidget {
  const _NewGoal();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(activeCardsProvider);
    final currencies = ref.watch(currenciesProvider);
    final limitReached =
        (cards.value?.isEmpty ?? false) && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;

    void retry() {
      ref.invalidate(activeCardsProvider);
      ref.invalidate(currenciesProvider);
    }

    return switch ((cards, currencies)) {
      (AsyncError(:final error), _) when !cards.isLoading => _loadError(error, retry),
      (_, AsyncError(:final error)) when !currencies.isLoading => _loadError(error, retry),
      (AsyncData(value: final cardList), _) when cardList.isEmpty => EmptyState.screen(
        icon: LucideIcons.piggyBank,
        title: 'Za štednju je potrebna kartica',
        message: 'Na cilj se uplaćuje s aktivne virtuelne kartice. Dodajte karticu ili aktivirajte postojeću.',
        actionLabel: 'Dodaj virtuelnu karticu',
        actionIcon: LucideIcons.plus,
        onAction: limitReached ? null : () => context.push(AppRoutes.newCard),
        actionNote: limitReached ? tooManyCardsMessage : null,
      ),
      (AsyncData(value: final cardList), AsyncData(value: final currencyList)) => _SavingsGoalForm(
        // Valute mojih aktivnih kartica, redom iz šifarnika
        currencies: [
          for (final currency in currencyList)
            if (cardList.any((card) => card.currencyCode == currency.code)) currency,
        ],
        defaultCurrencyCode: (cardList.where((card) => card.isDefault).firstOrNull ?? cardList.first).currencyCode,
      ),
      _ => const SkeletonList(padding: SavingsGoalFormScreen.padding),
    };
  }
}

class _EditGoal extends ConsumerWidget {
  const _EditGoal({required this.goalId});

  final int goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(savingsGoalProvider(goalId))
      .when(
        loading: () => const SkeletonList(padding: SavingsGoalFormScreen.padding),
        error: (error, _) => _loadError(error, () => ref.invalidate(savingsGoalProvider(goalId))),
        data: (goal) => _SavingsGoalForm(goal: goal),
      );
}

class _SavingsGoalForm extends ConsumerStatefulWidget {
  const _SavingsGoalForm({this.goal, this.currencies = const [], this.defaultCurrencyCode});

  /// Cilj koji se mijenja, a `null` je novi cilj.
  final SavingsGoalResponse? goal;
  final List<CurrencyResponse> currencies;
  final String? defaultCurrencyCode;

  @override
  ConsumerState<_SavingsGoalForm> createState() => _SavingsGoalFormState();
}

class _SavingsGoalFormState extends ConsumerState<_SavingsGoalForm> with ApiFormState<_SavingsGoalForm>, UnsavedInput {
  /// Najviše 100 znakova, kao `SavingsGoalInsertRequest.Name`.
  static const int nameMaxLength = 100;

  /// Rok se bira do deset godina unaprijed. Server ga ne ograničava, a kalendar traži zadnji dan.
  static const int maxDeadlineYears = 10;

  final _name = TextEditingController();
  final _target = TextEditingController();
  final _currencyName = TextEditingController();

  int? _currencyId;
  DateTime? _deadline;

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  String get _currencyCode =>
      widget.goal?.currencyCode ?? widget.currencies.firstWhere((currency) => currency.id == _currencyId).code;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    if (goal == null) {
      final currencies = widget.currencies;
      _currencyId = (currencies.where((c) => c.code == widget.defaultCurrencyCode).firstOrNull ?? currencies.first).id;
    } else {
      _name.text = goal.name;
      _target.text = MoneyFormatter.amountText(goal.targetAmount);
      _currencyName.text = goal.currencyCode;
      _deadline = goal.deadline;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _currencyName.dispose();
    super.dispose();
  }

  /// Cilj ne pomjera novac, pa ide bez potvrde. Novi cilj ustupa mjesto svojim detaljima, a izmjena se vraća nazad.
  Future<void> _save() => submit(() async {
    final repository = ref.read(savingsRepositoryProvider);
    final name = _name.text.trim();
    final cents = MoneyFormatter.parseCents(_target.text)!;
    final goal = widget.goal;
    final saved = goal == null
        ? await repository.create(name: name, targetCents: cents, currencyId: _currencyId!, deadline: _deadline)
        : await repository.update(goal.id, name: name, targetCents: cents, deadline: _deadline);
    if (!mounted) {
      return;
    }

    refreshSavings(ref);
    if (goal == null) {
      showTorvinSnackBar(context, 'Cilj „${saved.name}” je napravljen.');
      context.pushReplacement(AppRoutes.savingsGoalDetails(saved.id));
    } else {
      showTorvinSnackBar(context, 'Cilj „${saved.name}” je izmijenjen.');
      context.pop();
    }
  });

  @override
  Object get input => (_name.text, _target.text, _currencyId, _deadline);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    const padding = SavingsGoalFormScreen.padding;
    final today = _today;
    final isEdit = widget.goal != null;
    // Postojeći rok može biti prošao, pa ga kalendar mora moći pokazati
    final deadline = _deadline;
    final firstDate = deadline != null && deadline.isBefore(today) ? deadline : today;

    // "Sačuvaj" je na dnu ekrana kad forma ne puni ekran, kao "Nastavi" u formi slanja (1k)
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
                  TorvinTextField(
                    controller: _name,
                    label: 'Naziv',
                    hint: 'npr. Novi auto',
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: clearServerError,
                    forceErrorText: serverError('name'),
                    validator: Validators.combine([
                      Validators.required('Naziv je obavezan.'),
                      Validators.maxLength(nameMaxLength, 'Naziv može imati najviše $nameMaxLength znakova.'),
                    ]),
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  AmountCardField(
                    controller: _target,
                    label: 'Ciljani iznos',
                    currency: _currencyCode,
                    forceErrorText: serverError('targetAmount'),
                    onChanged: (_) => clearServerError('targetAmount'),
                    validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  if (isEdit)
                    TorvinTextField(
                      controller: _currencyName,
                      label: 'Valuta',
                      enabled: false,
                      helper: 'Valuta se ne mijenja, jer na cilju već može biti novca.',
                    )
                  else
                    TorvinDropdownField<int>(
                      label: 'Valuta',
                      helper: 'Uplaćuje se s vaše aktivne kartice u ovoj valuti.',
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
                  const SizedBox(height: AppConstants.spacingMD),
                  DateField(
                    label: 'Rok',
                    optional: true,
                    hint: 'Bez roka',
                    initialValue: _deadline,
                    firstDate: firstDate,
                    lastDate: DateTime(today.year + maxDeadlineYears, 12, 31),
                    forceErrorText: serverError('deadline'),
                    onChanged: (value) {
                      setState(() => _deadline = value);
                      clearServerError('deadline');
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
                  label: isEdit ? 'Sačuvaj izmjene' : 'Sačuvaj cilj',
                  icon: LucideIcons.check,
                  iconAlignment: IconAlignment.start,
                  busy: busy,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
