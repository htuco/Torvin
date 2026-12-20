import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/person_list_tile.dart';
import '../data/standing_order_response.dart';
import 'standing_order_appearance.dart';

/// Red liste naloga: primalac, učestalost i sljedeće izvršenje (samo dok je nalog aktivan) sa statusom i iznos.
class StandingOrderTile extends StatelessWidget {
  const StandingOrderTile({super.key, required this.order, required this.onTap});

  final StandingOrderResponse order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final next = order.nextExecutionAt;
    return PersonListTile(
      firstName: order.recipientFirstName,
      lastName: order.recipientLastName,
      subtitle: [order.frequency.label, if (next != null) 'Sljedeće ${DateFormatter.date(next)}'].join(' · '),
      statusLabel: order.status.label,
      statusTone: order.status.tone,
      amount: order.amount,
      currency: order.currencyCode,
      onTap: onTap,
    );
  }
}
