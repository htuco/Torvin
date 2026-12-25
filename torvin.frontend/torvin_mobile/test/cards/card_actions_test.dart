import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/cards/presentation/card_actions.dart';

void main() {
  Set<CardAction> enabled(String status, {bool blockedByAdmin = false}) => {
        for (final entry in cardActionsFor(status, blockedByAdmin: blockedByAdmin).entries)
          if (entry.value.enabled) entry.key,
      };

  Set<String> reasons(String status, {bool blockedByAdmin = false}) =>
      {for (final state in cardActionsFor(status, blockedByAdmin: blockedByAdmin).values) ?state.reason};

  test('kartica na čekanju se aktivira ili otkazuje, a ostalo čeka kod', () {
    expect(enabled(CardStatusCodes.pending), {CardAction.activate, CardAction.cancel});
    expect(reasons(CardStatusCodes.pending), {pendingReason});
  });

  test('aktivna se blokira, prijavljuje i prima novac', () {
    expect(enabled(CardStatusCodes.active), {CardAction.block, CardAction.report, CardAction.receive});
    expect(reasons(CardStatusCodes.active), {noBalanceToTransferReason});
  });

  test('aktivna prebacuje iznos samo uz balans i drugu aktivnu karticu iste valute', () {
    CardActionState transfer({required double balance, required bool target}) => cardActionsFor(
      CardStatusCodes.active,
      balance: balance,
      currencyCode: 'BAM',
      hasTargetCard: target,
    )[CardAction.ownTransfer]!;

    expect(transfer(balance: 120, target: true).enabled, isTrue);
    expect(transfer(balance: 120, target: false).reason, moveBalanceNeedsCardReason('BAM'));
    expect(transfer(balance: 0, target: true).reason, noBalanceToTransferReason);
    for (final status in [CardStatusCodes.pending, CardStatusCodes.blocked, CardStatusCodes.lost]) {
      expect(cardActionsFor(status, balance: 120, hasTargetCard: true), isNot(contains(CardAction.ownTransfer)));
    }
  });

  test('blokirana se deblokira i prijavljuje, ali ne prima novac', () {
    expect(enabled(CardStatusCodes.blocked), {CardAction.unblock, CardAction.report});
    expect(reasons(CardStatusCodes.blocked), {receiveNeedsActiveReason});
  });

  test('blokadu administratora vlasnik ne poništava, ali karticu i dalje može prijaviti', () {
    expect(enabled(CardStatusCodes.blocked, blockedByAdmin: true), {CardAction.report});
    expect(reasons(CardStatusCodes.blocked, blockedByAdmin: true), {blockedByAdminReason, receiveNeedsActiveReason});
  });

  test('izgubljena, ukradena, istekla i zatvorena nemaju nijednu akciju, uz razlog iz state machine-a', () {
    expect(enabled(CardStatusCodes.lost), isEmpty);
    expect(reasons(CardStatusCodes.lost), {lostReason});
    expect(enabled(CardStatusCodes.stolen), isEmpty);
    expect(reasons(CardStatusCodes.stolen), {stolenReason});
    expect(enabled(CardStatusCodes.expired), isEmpty);
    expect(reasons(CardStatusCodes.expired), {expiredReason});
    expect(enabled(CardStatusCodes.closed), isEmpty);
    expect(reasons(CardStatusCodes.closed), {closedReason});
  });

  test('izgubljena, ukradena ili istekla s balansom: prebacivanje, a bez ciljne kartice onemogućeno uz razlog', () {
    for (final status in [CardStatusCodes.lost, CardStatusCodes.stolen, CardStatusCodes.expired]) {
      final withTarget = cardActionsFor(status, balance: 120, currencyCode: 'BAM', hasTargetCard: true);
      final withoutTarget = cardActionsFor(status, balance: 120, currencyCode: 'BAM');

      expect(withTarget[CardAction.moveBalance]!.enabled, isTrue);
      expect(withoutTarget[CardAction.moveBalance]!.enabled, isFalse);
      expect(withoutTarget[CardAction.moveBalance]!.reason, moveBalanceNeedsCardReason('BAM'));
    }
  });

  test('prebacivanja nema bez balansa ni za karticu koja nije izgubljena ili ukradena', () {
    expect(cardActionsFor(CardStatusCodes.lost, hasTargetCard: true), isNot(contains(CardAction.moveBalance)));
    for (final status in [CardStatusCodes.active, CardStatusCodes.blocked, CardStatusCodes.closed]) {
      expect(cardActionsFor(status, balance: 120, hasTargetCard: true), isNot(contains(CardAction.moveBalance)));
    }
  });
}
