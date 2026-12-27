import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/person_list_tile.dart';
import '../data/money_request_response.dart';

/// Red liste zahtjeva: druga strana, poruka ili datum sa statusom i iznos bez predznaka, jer zahtjev ne pomjera
/// novac dok nije plaćen.
class MoneyRequestTile extends StatelessWidget {
  const MoneyRequestTile({super.key, required this.request, required this.onTap});

  final MoneyRequestResponse request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final note = request.note;
    return PersonListTile(
      firstName: request.counterpartyFirstName,
      lastName: request.counterpartyLastName,
      photoKey: request.counterpartyPhotoKey,
      subtitle: [DateFormatter.recent(request.createdAt), ?note].join(' · '),
      statusLabel: request.status.label,
      statusTone: request.status.tone,
      amount: request.amount,
      currency: request.currencyCode,
      onTap: onTap,
    );
  }
}
