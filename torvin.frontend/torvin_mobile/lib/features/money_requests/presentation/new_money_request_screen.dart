import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/amount_field.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../cards/data/card_providers.dart';
import '../../recipients/data/recipient_models.dart';
import '../../recipients/data/recipient_providers.dart';
import '../../transactions/presentation/recipient_picker.dart';
import '../data/money_request_providers.dart';

/// Novi zahtjev za novac: od koga, koliko i u kojoj valuti. Novac stiže na moju aktivnu karticu u valuti zahtjeva,
/// pa se valuta bira samo među valutama mojih aktivnih kartica, a bez aktivne kartice forma se ne otvara (upute §6).
class NewMoneyRequestScreen extends ConsumerWidget {
  const NewMoneyRequestScreen({super.key, this.payer});

  /// Osoba izabrana prije otvaranja forme (kontakt kartica omiljenog).
  final Recipient? payer;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao forma slanja (1k).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kartice, valute i omiljeni se traže paralelno. Omiljeni nisu preduslov, pa njihova greška ne ruši formu
    final cards = ref.watch(activeCardsProvider);
    final currencies = ref.watch(currenciesProvider);
    final favorites = ref.watch(favoritesRowProvider);
    final limitReached =
        (cards.value?.isEmpty ?? false) && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;

    void retry() {
      ref.invalidate(activeCardsProvider);
      ref.invalidate(currenciesProvider);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Novi zahtjev')),
      body: switch ((cards, currencies)) {
        (AsyncError(:final error), _) when !cards.isLoading => ErrorState.screen(
          title: 'Forma se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: retry,
        ),
        (_, AsyncError(:final error)) when !currencies.isLoading => ErrorState.screen(
          title: 'Forma se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: retry,
        ),
        (AsyncData(value: final cardList), _) when cardList.isEmpty => EmptyState.screen(
          icon: LucideIcons.handCoins,
          title: 'Za zahtjev je potrebna kartica',
          message: 'Traženi novac stiže na aktivnu virtuelnu karticu. Dodajte karticu ili aktivirajte postojeću.',
          actionLabel: 'Dodaj virtuelnu karticu',
          actionIcon: LucideIcons.plus,
          onAction: limitReached ? null : () => context.push(AppRoutes.newCard),
          actionNote: limitReached ? tooManyCardsMessage : null,
        ),
        (AsyncData(value: final cardList), AsyncData(value: final currencyList)) => _NewMoneyRequestForm(
          payer: payer,
          // Valute mojih aktivnih kartica, redom iz šifarnika
          currencies: [
            for (final currency in currencyList)
              if (cardList.any((card) => card.currencyCode == currency.code)) currency,
          ],
          defaultCurrencyCode: (cardList.where((card) => card.isDefault).firstOrNull ?? cardList.first).currencyCode,
          favorites: favorites.value ?? const [],
          favoritesError: favorites.hasError ? ApiException.messageOf(favorites.error!) : null,
        ),
        _ => const SkeletonList(padding: NewMoneyRequestScreen.padding),
      },
    );
  }
}

class _NewMoneyRequestForm extends ConsumerStatefulWidget {
  const _NewMoneyRequestForm({
    required this.payer,
    required this.currencies,
    required this.defaultCurrencyCode,
    required this.favorites,
    required this.favoritesError,
  });

  final Recipient? payer;
  final List<CurrencyResponse> currencies;
  final String defaultCurrencyCode;
  final List<FavoriteRecipientResponse> favorites;
  final String? favoritesError;

  @override
  ConsumerState<_NewMoneyRequestForm> createState() => _NewMoneyRequestFormState();
}

class _NewMoneyRequestFormState extends ConsumerState<_NewMoneyRequestForm> with ApiFormState<_NewMoneyRequestForm>, UnsavedInput {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  late int _currencyId;
  late Recipient? _payer = widget.payer;

  /// Greška skeniranog koda (`code`), ispod primaoca dok se primalac ne promijeni.
  String? _codeError;
  bool _scanning = false;

  CurrencyResponse get _currency => widget.currencies.firstWhere((currency) => currency.id == _currencyId);

  @override
  void initState() {
    super.initState();
    final currencies = widget.currencies;
    _currencyId =
        (currencies.where((currency) => currency.code == widget.defaultCurrencyCode).firstOrNull ?? currencies.first)
            .id;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _clearPayerError() {
    clearServerError('payerUserId');
    if (_codeError != null) {
      setState(() => _codeError = null);
    }
  }

  /// Iz skeniranog koda se uzima samo osoba. Iznos u kodu je ono što vlasnik koda želi primiti, pa za zahtjev ne važi.
  Future<void> _scan() async {
    final code = await ref.read(scanCodeProvider)(context);
    if (code == null || !mounted) {
      return;
    }

    _clearPayerError();
    setState(() => _scanning = true);
    try {
      final resolved = await ref.read(recipientsRepositoryProvider).resolveCode(code);
      if (mounted) {
        setState(() => _payer = Recipient.fromCode(resolved));
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _codeError = error.fieldError('code') ?? error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _scanning = false);
      }
    }
  }

  /// Zahtjev ne pomjera novac i može se otkazati, pa ide bez dijaloga potvrde. Poslije slanja forma ustupa mjesto
  /// detaljima novog zahtjeva, pa Back ne vraća na već poslan zahtjev.
  Future<void> _send() => submit(() async {
    final cents = MoneyFormatter.parseCents(_amount.text)!;
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final request = await ref
        .read(moneyRequestsRepositoryProvider)
        .create(payerUserId: _payer!.userId, amountCents: cents, currencyId: _currencyId, note: note);
    if (!mounted) {
      return;
    }
    refreshMoneyRequests(ref);
    ref.read(sentMoneyRequestsProvider.notifier).sent();
    final amount = MoneyFormatter.format(request.amount, currency: request.currencyCode);
    showTorvinSnackBar(context, 'Zahtjev za $amount je poslan.');
    context.pushReplacement(AppRoutes.moneyRequestDetails(request.id));
  });

  @override
  Object get input => (_payer?.userId, _amount.text, _currencyId, _note.text);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    const padding = NewMoneyRequestScreen.padding;
    // "Pošalji zahtjev" je na dnu ekrana kad forma ne puni ekran, kao "Nastavi" u formi slanja (1k)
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
                  RecipientPicker(
                    selected: _payer,
                    favorites: widget.favorites,
                    favoritesError: widget.favoritesError,
                    scanning: _scanning,
                    error: serverError('payerUserId') ?? _codeError,
                    onEdited: _clearPayerError,
                    onScan: _scan,
                    onSelected: (value) => setState(() => _payer = value),
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  AmountCardField(
                    controller: _amount,
                    label: 'Iznos',
                    currency: _currency.code,
                    forceErrorText: serverError('amount'),
                    onChanged: (_) => clearServerError('amount'),
                    validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  TorvinDropdownField<int>(
                    label: 'Valuta',
                    helper: 'Novac stiže na vašu aktivnu karticu u ovoj valuti.',
                    initialValue: _currencyId,
                    items: [
                      for (final currency in widget.currencies)
                        DropdownMenuItem(value: currency.id, child: Text('${currency.code} · ${currency.name}')),
                    ],
                    forceErrorText: serverError('currencyId'),
                    validator: (value) => value == null ? 'Valuta je obavezna.' : null,
                    onChanged: (value) {
                      setState(() => _currencyId = value!);
                      clearServerError('currencyId');
                    },
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  TorvinTextField(
                    controller: _note,
                    label: 'Poruka',
                    optional: true,
                    hint: 'npr. Karte za kino',
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: clearServerError,
                    forceErrorText: serverError('note'),
                    validator: Validators.maxLength(
                      Validators.noteMaxLength,
                      'Poruka može imati najviše ${Validators.noteMaxLength} znakova.',
                    ),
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
                  label: 'Pošalji zahtjev',
                  icon: LucideIcons.send,
                  // Završna akcija bez potvrde, pa `send` stoji ispred teksta kao "Pošalji" u DS-u
                  iconAlignment: IconAlignment.start,
                  busy: busy,
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
