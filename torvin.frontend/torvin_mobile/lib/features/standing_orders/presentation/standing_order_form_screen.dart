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
import '../../transactions/presentation/card_picker_field.dart';
import '../../transactions/presentation/recipient_picker.dart';
import '../data/next_run.dart';
import '../data/standing_order_providers.dart';

/// Novi trajni nalog ili izmjena postojećeg ([orderId]). Nalog plaća s moje aktivne kartice, pa se bez nje novi nalog
/// ne otvara (upute §6). Izmjena ne mijenja primaoca (drugi primalac je novi nalog), a datum početka samo dok nalog
/// nije nijednom izvršavan, kao `StandingOrderService.UpdateAsync`.
class StandingOrderFormScreen extends ConsumerWidget {
  const StandingOrderFormScreen({super.key, this.orderId});

  final int? orderId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao forma slanja (1k).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderId = this.orderId;
    return Scaffold(
      appBar: AppBar(title: Text(orderId == null ? 'Novi nalog' : 'Izmjena naloga')),
      body: orderId == null ? const _NewOrder() : _EditOrder(orderId: orderId),
    );
  }
}

Widget _loadError(Object error, VoidCallback onRetry) =>
    ErrorState.screen(title: 'Forma se nije učitala', message: ApiException.messageOf(error), onRetry: onRetry);

/// Novi nalog: aktivne kartice i omiljeni se traže paralelno. Omiljeni nisu preduslov, pa njihova greška ne ruši formu.
class _NewOrder extends ConsumerWidget {
  const _NewOrder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(activeCardsProvider);
    final favorites = ref.watch(favoritesRowProvider);
    final limitReached =
        (cards.value?.isEmpty ?? false) && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;

    return switch (cards) {
      AsyncError(:final error) when !cards.isLoading => _loadError(error, () => ref.invalidate(activeCardsProvider)),
      AsyncData(value: final cardList) when cardList.isEmpty => EmptyState.screen(
        icon: LucideIcons.repeat,
        title: 'Za nalog je potrebna kartica',
        message: 'Trajni nalog plaća s aktivne virtuelne kartice. Dodajte karticu ili aktivirajte postojeću.',
        actionLabel: 'Dodaj virtuelnu karticu',
        actionIcon: LucideIcons.plus,
        onAction: limitReached ? null : () => context.push(AppRoutes.newCard),
        actionNote: limitReached ? tooManyCardsMessage : null,
      ),
      AsyncData(value: final cardList) => _StandingOrderForm(
        cards: cardList,
        favorites: favorites.value ?? const [],
        favoritesError: favorites.hasError ? ApiException.messageOf(favorites.error!) : null,
      ),
      _ => const SkeletonList(padding: StandingOrderFormScreen.padding),
    };
  }
}

/// Izmjena: nalog, aktivne kartice i historija pokušaja (izvršavan nalog ne mijenja početak) se traže paralelno.
/// Pauziran nalog smije zadržati svoju neaktivnu karticu, pa se ona dodaje izboru kad nije među aktivnima.
class _EditOrder extends ConsumerWidget {
  const _EditOrder({required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(standingOrderProvider(orderId));
    final cards = ref.watch(activeCardsProvider);
    final executions = ref.watch(standingOrderExecutionsProvider((orderId: orderId, status: null)));

    void retry() {
      ref.invalidate(standingOrderProvider(orderId));
      ref.invalidate(activeCardsProvider);
      ref.invalidate(standingOrderExecutionsProvider((orderId: orderId, status: null)));
    }

    final failed = [order, cards, executions].where((value) => value.hasError && !value.isLoading).firstOrNull;
    if (failed != null) {
      return _loadError(failed.error!, retry);
    }

    final orderValue = order.value;
    final cardList = cards.value;
    final executionPage = executions.value;
    if (orderValue == null || cardList == null || executionPage == null) {
      return const SkeletonList(padding: StandingOrderFormScreen.padding);
    }
    if (!orderValue.status.canEdit) {
      return EmptyState.screen(
        icon: LucideIcons.circleX,
        title: 'Nalog se ne može mijenjati',
        message:
            'Mijenjati se može samo aktivan ili pauziran nalog. Ovaj nalog je ${orderValue.status.label.toLowerCase()}.',
      );
    }

    final hasOwnCard = cardList.any((card) => card.id == orderValue.sourceCardId);
    final ownCard = hasOwnCard ? null : ref.watch(cardProvider(orderValue.sourceCardId));
    if (ownCard != null && ownCard.hasError && !ownCard.isLoading) {
      return _loadError(ownCard.error!, () => ref.invalidate(cardProvider(orderValue.sourceCardId)));
    }
    if (ownCard != null && ownCard.value == null) {
      return const SkeletonList(padding: StandingOrderFormScreen.padding);
    }

    return _StandingOrderForm(
      order: orderValue,
      wasExecuted: executionPage.items.isNotEmpty,
      cards: [?ownCard?.value, ...cardList],
      favorites: const [],
      favoritesError: null,
    );
  }
}

class _StandingOrderForm extends ConsumerStatefulWidget {
  const _StandingOrderForm({
    this.order,
    this.wasExecuted = false,
    required this.cards,
    required this.favorites,
    required this.favoritesError,
  });

  /// Nalog koji se mijenja, a `null` je novi nalog.
  final StandingOrderResponse? order;

  /// Nalog ima bar jedan pokušaj, pa server ne prima novi datum početka.
  final bool wasExecuted;
  final List<CardResponse> cards;
  final List<FavoriteRecipientResponse> favorites;
  final String? favoritesError;

  @override
  ConsumerState<_StandingOrderForm> createState() => _StandingOrderFormState();
}

class _StandingOrderFormState extends ConsumerState<_StandingOrderForm> with ApiFormState<_StandingOrderForm>, UnsavedInput {
  /// Početak najviše godinu dana unaprijed, kao `StandingOrderService.MaxStartDaysAhead`.
  static const int maxStartDaysAhead = 365;

  /// Kraj se bira do deset godina od početka. Server ga ne ograničava, a kalendar traži zadnji dan.
  static const int maxEndYears = 10;

  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _recipientName = TextEditingController();

  late int _cardId;
  late StandingOrderFrequency _frequency;
  DateTime? _startDate;
  DateTime? _endDate;
  Recipient? _recipient;

  /// Greška skeniranog koda (`code`), ispod primaoca dok se primalac ne promijeni.
  String? _codeError;
  bool _scanning = false;

  bool get _isEdit => widget.order != null;

  /// Danas po kalendaru uređaja, bez vremena.
  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  CardResponse get _card => widget.cards.firstWhere((card) => card.id == _cardId);

  @override
  void initState() {
    super.initState();
    final order = widget.order;
    if (order == null) {
      _cardId = (widget.cards.where((card) => card.isDefault).firstOrNull ?? widget.cards.first).id;
      _frequency = StandingOrderFrequency.monthly;
      _startDate = _today;
    } else {
      _cardId = order.sourceCardId;
      _frequency = order.frequency;
      _startDate = order.startDate;
      _endDate = order.frequency == StandingOrderFrequency.once ? null : order.endDate;
      _amount.text = MoneyFormatter.amountText(order.amount);
      _note.text = order.note ?? '';
      _recipientName.text = order.recipientName;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _recipientName.dispose();
    super.dispose();
  }

  void _clearRecipientError() {
    clearServerError('recipientUserId');
    if (_codeError != null) {
      setState(() => _codeError = null);
    }
  }

  /// Iz skeniranog koda se uzima samo osoba. Iznos u kodu važi za jedno slanje, a ne za nalog.
  Future<void> _scan() async {
    final code = await ref.read(scanCodeProvider)(context);
    if (code == null || !mounted) {
      return;
    }

    _clearRecipientError();
    setState(() => _scanning = true);
    try {
      final resolved = await ref.read(recipientsRepositoryProvider).resolveCode(code);
      if (mounted) {
        setState(() => _recipient = Recipient.fromCode(resolved));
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

  /// Sljedeće izvršenje po izabranim datumima, isto pravilo kao server (`NextRun`). `null` dok početak nije izabran.
  /// Dok izmjena aktivnog naloga ne dira termine, važi serverov termin, jer server preskače termin koji je danas već
  /// uspješno plaćen, a forma historiju ne čita.
  String? get _nextRunNote {
    final start = _startDate;
    if (start == null) {
      return null;
    }

    final today = _today;
    final end = _frequency == StandingOrderFrequency.once ? start : _endDate;
    final order = widget.order;
    final serverNext = order?.nextExecutionAt;
    final unchanged =
        order != null && order.frequency == _frequency && order.startDate == start && order.endDate == end;
    final next = unchanged && serverNext != null
        ? DateUtils.dateOnly(serverNext.toLocal())
        : NextRun.occurrenceOnOrAfter(_frequency, start, end, today.isAfter(start) ? today : start);
    if (next == null) {
      return 'Nalog u tom periodu nema više nijedno izvršenje.';
    }

    final date = DateFormatter.date(next);
    return widget.order?.status == StandingOrderStatus.paused
        ? 'Nalog je pauziran. Ako ga nastavite, sljedeće izvršenje je $date.'
        : 'Sljedeće izvršenje: $date';
  }

  /// Nalog se može pauzirati ili otkazati, a ne pomjera novac odmah, pa ide bez dijaloga potvrde. Novi nalog ustupa
  /// mjesto svojim detaljima, pa Back ne vraća na već snimljenu formu; izmjena se vraća na detalje.
  Future<void> _save() => submit(() async {
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final input = (
      sourceCardId: _cardId,
      amountCents: MoneyFormatter.parseCents(_amount.text)!,
      frequency: _frequency,
      startDate: _startDate!,
      endDate: _endDate,
      note: note,
    );
    final repository = ref.read(standingOrdersRepositoryProvider);
    final order = widget.order;
    final saved = order == null
        ? await repository.create(recipientUserId: _recipient!.userId, input: input)
        : await repository.update(order.id, input);
    if (!mounted) {
      return;
    }

    refreshStandingOrders(ref);
    final amount = MoneyFormatter.format(saved.amount, currency: saved.currencyCode);
    if (order == null) {
      showTorvinSnackBar(context, 'Nalog za $amount je zakazan.');
      context.pushReplacement(AppRoutes.standingOrderDetails(saved.id));
    } else {
      showTorvinSnackBar(context, 'Nalog za $amount je izmijenjen.');
      context.pop();
    }
  });

  @override
  Object get input => (_recipient?.userId, _cardId, _amount.text, _frequency, _startDate, _endDate, _note.text);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    const padding = StandingOrderFormScreen.padding;
    final once = _frequency == StandingOrderFrequency.once;
    final startLocked = widget.wasExecuted;
    final today = _today;
    final nextRunNote = _nextRunNote;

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
                  if (_isEdit)
                    TorvinTextField(
                      controller: _recipientName,
                      label: 'Primalac',
                      enabled: false,
                      helper: 'Primalac se ne mijenja. Za drugog primaoca napravite novi nalog.',
                    )
                  else
                    RecipientPicker(
                      selected: _recipient,
                      favorites: widget.favorites,
                      favoritesError: widget.favoritesError,
                      scanning: _scanning,
                      error: serverError('recipientUserId') ?? _codeError,
                      onEdited: _clearRecipientError,
                      onScan: _scan,
                      onSelected: (value) => setState(() => _recipient = value),
                    ),
                  const SizedBox(height: AppConstants.spacingMD),
                  CardPickerField(
                    label: 'Sa kartice',
                    cards: widget.cards,
                    initialValue: _cardId,
                    forceErrorText: serverError('sourceCardId'),
                    onChanged: (value) {
                      setState(() => _cardId = value);
                      clearServerError('sourceCardId');
                    },
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  AmountCardField(
                    controller: _amount,
                    label: 'Iznos',
                    currency: _card.currencyCode,
                    forceErrorText: serverError('amount'),
                    onChanged: (_) => clearServerError('amount'),
                    validator: Validators.combine([Validators.required('Iznos je obavezan.'), Validators.amount]),
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  TorvinDropdownField<StandingOrderFrequency>(
                    label: 'Učestalost',
                    initialValue: _frequency,
                    items: [
                      for (final frequency in StandingOrderFrequency.values)
                        DropdownMenuItem(value: frequency, child: Text(frequency.label)),
                    ],
                    forceErrorText: serverError('frequency'),
                    validator: (value) => value == null ? 'Učestalost je obavezna.' : null,
                    onChanged: (value) {
                      setState(() => _frequency = value!);
                      clearServerError('frequency');
                    },
                  ),
                  const SizedBox(height: AppConstants.spacingMD),
                  DateField(
                    label: once ? 'Datum' : 'Datum početka',
                    initialValue: _startDate,
                    firstDate: today,
                    lastDate: today.add(const Duration(days: maxStartDaysAhead)),
                    enabled: !startLocked,
                    helper: startLocked ? 'Ne mijenja se jer je nalog već izvršavan.' : null,
                    // Jednokratni nalog nema polje kraja, pa greška kraja sa servera (npr. nema više termina) stoji ovdje
                    forceErrorText: serverError('startDate') ?? (once ? serverError('endDate') : null),
                    validator: (value) => value == null ? 'Datum početka je obavezan.' : null,
                    onChanged: (value) {
                      setState(() => _startDate = value);
                      clearServerError('startDate');
                    },
                  ),
                  if (!once) ...[
                    const SizedBox(height: AppConstants.spacingMD),
                    DateField(
                      label: 'Datum kraja',
                      optional: true,
                      hint: 'Bez kraja',
                      initialValue: _endDate,
                      firstDate: _startDate ?? today,
                      lastDate: DateTime((_startDate ?? today).year + maxEndYears, 12, 31),
                      forceErrorText: serverError('endDate'),
                      validator: (value) {
                        final start = _startDate;
                        return value != null && start != null && value.isBefore(start)
                            ? 'Datum kraja ne može biti prije datuma početka.'
                            : null;
                      },
                      onChanged: (value) {
                        setState(() => _endDate = value);
                        clearServerError('endDate');
                      },
                    ),
                  ],
                  if (nextRunNote != null) ...[
                    // Napomena se odnosi na datume iznad, pa je 8 ispod njih, kao napomena ispod polja u 1k
                    const SizedBox(height: AppConstants.spacingSM),
                    InfoNote(nextRunNote),
                  ],
                  const SizedBox(height: AppConstants.spacingMD),
                  TorvinTextField(
                    controller: _note,
                    label: 'Napomena',
                    optional: true,
                    hint: 'npr. Kirija',
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: clearServerError,
                    forceErrorText: serverError('note'),
                    validator: Validators.note,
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
                  label: _isEdit ? 'Sačuvaj izmjene' : 'Zakaži nalog',
                  icon: _isEdit ? LucideIcons.check : LucideIcons.calendarCheck,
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
