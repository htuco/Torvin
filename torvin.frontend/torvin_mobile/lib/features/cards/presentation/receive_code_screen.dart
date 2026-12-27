import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/header_action_button.dart';
import '../data/card_providers.dart';
import '../data/cards_repository.dart';
import 'receive_code_panel.dart';
import 'receive_code_qr.dart';

/// QR kod kojim drugi korisnik šalje novac na moju karticu (task 68, `68-qr-dizajn.png`). Kod potpisuje server, važi 15
/// minuta i može nositi iznos. Na ekranu je samo kod koji važi i nosi baš iznos iz polja.
class ReceiveCodeScreen extends ConsumerStatefulWidget {
  const ReceiveCodeScreen({super.key, required this.cardId});

  final int cardId;

  @override
  ConsumerState<ReceiveCodeScreen> createState() => _ReceiveCodeScreenState();
}

class _ReceiveCodeScreenState extends ConsumerState<ReceiveCodeScreen> {
  static const List<int> _quickAmounts = [10, 20, 50, 100];

  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final ValueNotifier<Duration> _remaining = ValueNotifier(Duration.zero);
  late final AppLifecycleListener _lifecycle;
  late int _cardId = widget.cardId;

  /// Iznos koji je tražen od servera. `null` je kod bez iznosa.
  int? _amountCents;

  /// Kucanje traži kod tek kad kratko stane, da se ne pravi novi za svaku cifru.
  Timer? _typing;

  /// Odbrojavanje. Stoji dok se ekran ne vidi, pa se tada ne traži ni novi kod.
  Timer? _clock;

  /// Istekli kod za koji je novi već zatražen.
  String? _expiredCode;

  bool _sharing = false;

  ReceiveCodeRequest get _request => (cardId: _cardId, amountCents: _amountCents);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _stopClock, onShow: () => setState(_startClock));
  }

  // Sakriven tab i ekran ispod drugog imaju isključen `TickerMode`, a promjena stiže ovdje
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startClock();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _stopClock();
    _lifecycle.dispose();
    _remaining.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
  }

  void _startClock() {
    _stopClock();
    if (TickerMode.valuesOf(context).enabled) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
    }
  }

  Duration _left(ReceiveCode code) => code.validUntil.difference(ref.read(nowProvider)());

  /// Više od punog roka ostaje samo kad je sat telefona vraćen unazad, pa se ni takvom kodu ne vjeruje.
  bool _isValid(ReceiveCode code) {
    final left = _left(code);
    return left > Duration.zero && left <= receiveCodeLifetime;
  }

  /// Kod koji istekne na otvorenom ekranu zamijeni novi. Za svaki istekli kod se pokuša jednom, a dalje čeka "Pokušaj
  /// ponovo", da se bez mreže server ne zove u krug.
  void _tick() {
    if (!mounted || _clock == null) {
      return;
    }
    final state = ref.read(receiveCodeProvider(_request));
    final code = state.value;
    if (code == null) {
      return;
    }
    _remaining.value = _left(code);
    if (!_isValid(code) && !state.isLoading && code.code != _expiredCode) {
      _expiredCode = code.code;
      _refresh();
    }
  }

  void _refresh() {
    ref.invalidate(receiveCodeProvider(_request));
    setState(() {});
  }

  void _onTyped(String text) {
    _typing?.cancel();
    if (Validators.amount(text) == null) {
      _typing = Timer(AppConstants.receiveCodeTypingDelay, _apply);
    }
    setState(() {});
  }

  /// Iznos iz polja odmah ide u kod (čip, X ili kraj kucanja).
  void _apply() {
    _typing?.cancel();
    setState(() => _amountCents = MoneyFormatter.parseCents(_amount.text));
  }

  void _setAmount(int? cents) {
    final text = cents == null ? '' : MoneyFormatter.centsText(cents);
    // Kursor na kraj, da se poslije čipa nastavi kucati iza iznosa
    _amount.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    _formKey.currentState!.validate();
    _apply();
  }

  Future<void> _changeCard(List<CardResponse> cards) async {
    final chosen = await showTorvinSheet<int>(
      context,
      builder: (_) => ReceiveCardSheet(cards: cards, selectedId: _cardId),
    );
    if (chosen != null && mounted) {
      setState(() => _cardId = chosen);
    }
  }

  Future<void> _share(ReceiveCode code, CardResponse card) async {
    setState(() => _sharing = true);
    try {
      final amount = code.amount;
      final image = await receiveCodeImage(
        code: code.code,
        cardLabel: card.label,
        validUntil: DateFormatter.time(code.expiresAt),
        amount: amount == null ? null : MoneyFormatter.format(amount, currency: card.currencyCode),
      );
      await ref.read(receiveCodeSharingProvider).share(image);
    } on Exception {
      if (mounted) {
        showTorvinSnackBar(context, 'Kod se nije podijelio. Pokušajte ponovo.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = receiveCodeProvider(_request);
    // Dok stari kod još važi ostaje na ekranu, pa se neuspjelo osvježavanje javi porukom
    ref.listen(request, (_, next) {
      // Odbrojavanje novog koda kreće odmah, a ne tek s prvom sekundom
      _tick();
      if (next case AsyncError(:final error, value: final code?)
          when _clock != null && !next.isLoading && _isValid(code)) {
        showTorvinSnackBar(context, ApiException.messageOf(error), isError: true);
      }
    });
    final state = ref.watch(request);
    final cardState = ref.watch(cardProvider(_cardId));
    final activeCards = ref.watch(activeCardsProvider);
    // Izabrana kartica je već na listi, pa se vidi i dok svježa ne stigne
    final card = cardState.value ?? activeCards.value?.where((card) => card.id == _cardId).firstOrNull;

    final error = state.error;
    final typedCents = MoneyFormatter.parseCents(_amount.text);
    final amountError = error is ApiException && typedCents == _amountCents ? error.fieldError('amount') : null;
    final amountValid = Validators.amount(_amount.text) == null && amountError == null;
    final value = state.value;
    final code = value != null && amountValid && typedCents == _amountCents && _isValid(value) ? value : null;
    final currency = card?.currencyCode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('QR za primanje'),
        actions: [
          HeaderActionButton(
            tooltip: 'Podijeli kod',
            icon: LucideIcons.share,
            onPressed: code == null || card == null || _sharing ? null : () => _share(code, card),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          AppConstants.cardDetailsTop,
          AppConstants.spacingLG,
          AppConstants.spacingLG,
        ).withBottomInset(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (card == null && cardState.hasError && !cardState.isLoading)
              ErrorState(
                title: 'Kartica se nije učitala',
                message: ApiException.messageOf(cardState.error!),
                onRetry: () => ref.invalidate(cardProvider(_cardId)),
              )
            else
              ReceiveCardRow(
                card: card,
                onChange: activeCards.value?.any((card) => card.id != _cardId) ?? false
                    ? () => _changeCard(activeCards.value!)
                    : null,
              ),
            if (activeCards.hasError) ...[
              const SizedBox(height: AppConstants.spacingSM),
              InfoNote('Ostale kartice se nisu učitale. ${ApiException.messageOf(activeCards.error!)}'),
            ],
            const SizedBox(height: AppConstants.spacingMD),
            ReceiveCodePanel(
              code: code,
              amount: amountValid && typedCents != null && currency != null
                  ? MoneyFormatter.format(MoneyFormatter.fromCents(typedCents), currency: currency)
                  : null,
              remaining: _remaining,
              refreshing: state.isLoading,
              invalidAmount: !amountValid,
              error: state.hasError && !state.isLoading && amountValid && typedCents == _amountCents
                  ? ApiException.messageOf(error!)
                  : null,
              onRefresh: _refresh,
              onRetry: () {
                ref.invalidate(cardProvider(_cardId));
                _refresh();
              },
            ),
            const SizedBox(height: AppConstants.spacingRow),
            Text(
              'Pokažite kod osobi koja vam šalje novac.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            Form(
              key: _formKey,
              child: AmountField(
                controller: _amount,
                label: 'Iznos',
                optional: true,
                currency: currency,
                highlighted: _amount.text.isNotEmpty,
                onClear: _amount.text.isEmpty ? null : () => _setAmount(null),
                forceErrorText: amountError,
                onChanged: _onTyped,
                validator: Validators.amount,
              ),
            ),
            const SizedBox(height: AppConstants.spacingSM),
            Row(
              spacing: AppConstants.spacingSM,
              children: [
                for (final amount in _quickAmounts)
                  Expanded(
                    child: QuickAmountTile(
                      label: currency == null ? '$amount' : '$amount $currency',
                      selected: typedCents == amount * MoneyFormatter.centsPerUnit,
                      onTap: () => _setAmount(amount * MoneyFormatter.centsPerUnit),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSM),
            Text('Pošiljalac dobija popunjen iznos.', style: FieldNote.captionStyle(Theme.of(context))),
          ],
        ),
      ),
    );
  }
}
