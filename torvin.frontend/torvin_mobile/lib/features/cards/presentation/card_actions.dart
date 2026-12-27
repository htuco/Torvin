import 'package:torvin_core/torvin_core.dart';

/// Akcije vlasnika u detaljima kartice.
enum CardAction { activate, cancel, block, unblock, report, receive, moveBalance, ownTransfer }

/// Da li je akcija dostupna, a ako nije, zašto. Razlog se prikazuje ispod akcija.
class CardActionState {
  const CardActionState.enabled() : enabled = true, reason = null;

  const CardActionState.disabled(String this.reason) : enabled = false;

  final bool enabled;
  final String? reason;
}

// Poruke su iste kao na backendu (`CardStateMachine`, `ReceiveCodeService`), da korisnik ne dobije dva objašnjenja
const String pendingReason = 'Kartica još nije aktivirana kodom iz emaila.';
const String receiveNeedsActiveReason = 'Kod za primanje se pravi samo za aktivnu karticu.';
const String lostReason = 'Kartica prijavljena kao izgubljena ne može se ponovo aktivirati.';
const String stolenReason = 'Kartica prijavljena kao ukradena ne može se ponovo aktivirati.';
const String expiredReason = 'Istekla kartica ne može se ponovo koristiti.';
const String closedReason = 'Zatvorena kartica ne može promijeniti status.';
// Isto kao `CardService.BlockedByAdmin`
const String blockedByAdminReason = 'Karticu je blokirao administrator. Obratite se podršci.';

const String noBalanceToTransferReason = 'Na kartici nema novca za prebacivanje.';

/// Novac se prebacuje samo na moju drugu aktivnu karticu iste valute (`TransactionService`).
String moveBalanceNeedsCardReason(String currencyCode) =>
    'Za prebacivanje vam treba druga aktivna kartica u valuti $currencyCode.';

/// Cijeli balans se prebacuje s izgubljene, ukradene ili istekle kartice koja ga ima (`CardStateMachine.MovesWholeBalance`).
bool canMoveBalance(String statusCode, double balance) =>
    const {CardStatusCodes.lost, CardStatusCodes.stolen, CardStatusCodes.expired}.contains(statusCode) && balance > 0;

/// Šta vlasnik može uraditi s karticom u datom statusu. Ovo samo prikazuje dugmad: dozvoljene prelaze i dalje
/// odlučuje server (`CardStateMachine` i provjera blokade administratora). Izgubljena, ukradena ili istekla kartica s
/// balansom ima još samo prebacivanje cijelog balansa, a aktivna prebacuje iznos po izboru. Za oboje treba moja druga
/// aktivna kartica iste valute (`hasTargetCard`).
Map<CardAction, CardActionState> cardActionsFor(
  String statusCode, {
  bool blockedByAdmin = false,
  double balance = 0,
  String currencyCode = '',
  bool hasTargetCard = false,
}) {
  const on = CardActionState.enabled();
  return switch (statusCode) {
    CardStatusCodes.pending => {
        CardAction.activate: on,
        CardAction.cancel: on,
        CardAction.block: const CardActionState.disabled(pendingReason),
        CardAction.report: const CardActionState.disabled(pendingReason),
        CardAction.receive: const CardActionState.disabled(pendingReason),
      },
    CardStatusCodes.active => {
        CardAction.block: on,
        CardAction.report: on,
        CardAction.receive: on,
        CardAction.ownTransfer: switch ((balance > 0, hasTargetCard)) {
          (false, _) => const CardActionState.disabled(noBalanceToTransferReason),
          (true, false) => CardActionState.disabled(moveBalanceNeedsCardReason(currencyCode)),
          (true, true) => on,
        },
      },
    CardStatusCodes.blocked => {
        // Blokadu administratora vlasnik ne poništava ni prijavom, jer se s prijavljene kartice prebacuje balans
        CardAction.unblock: blockedByAdmin ? const CardActionState.disabled(blockedByAdminReason) : on,
        CardAction.report: blockedByAdmin ? const CardActionState.disabled(blockedByAdminReason) : on,
        CardAction.receive: const CardActionState.disabled(receiveNeedsActiveReason),
      },
    CardStatusCodes.lost || CardStatusCodes.stolen || CardStatusCodes.expired => {
        ..._allDisabled(switch (statusCode) {
          CardStatusCodes.lost => lostReason,
          CardStatusCodes.stolen => stolenReason,
          _ => expiredReason,
        }),
        if (canMoveBalance(statusCode, balance))
          CardAction.moveBalance:
              hasTargetCard ? on : CardActionState.disabled(moveBalanceNeedsCardReason(currencyCode)),
      },
    _ => _allDisabled(closedReason),
  };
}

Map<CardAction, CardActionState> _allDisabled(String reason) => {
      CardAction.block: CardActionState.disabled(reason),
      CardAction.report: CardActionState.disabled(reason),
      CardAction.receive: CardActionState.disabled(reason),
    };
