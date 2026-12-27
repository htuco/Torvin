import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/details_panel.dart';
import '../../recipients/data/recipient_models.dart';

/// Potvrda prije slanja novca (upute §6): iznos, primalac, kartica, napomena i datum (1l). Vraća `true` samo na
/// "Potvrdi i pošalji", a "Uredi", X i klik van dijaloga ne šalju ništa i vraćaju na formu.
Future<bool> showConfirmTransactionDialog(
  BuildContext context, {
  required String amount,
  required Recipient recipient,
  required String cardLabel,
  required String? note,
}) async {
  final confirmed = await showTorvinDialog<bool>(
    context,
    builder: (context) => TorvinDialog(
      icon: LucideIcons.send,
      title: 'Poslati $amount?',
      confirmLabel: 'Potvrdi i pošalji',
      confirmIcon: LucideIcons.shieldCheck,
      cancelLabel: 'Uredi',
      // "Potvrdi i pošalji" sa štitom ne stane u pola širine dijaloga, pa su dugmad jedno ispod drugog kao u 1l
      stackedActions: true,
      onConfirm: () => Navigator.of(context).pop(true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailsPanel(
            children: [
              DetailsRow.text(
                icon: LucideIcons.user,
                label: 'Primalac',
                text: '${recipient.fullName} (@${recipient.username})',
              ),
              DetailsRow.text(icon: LucideIcons.creditCard, label: 'Sa kartice', text: cardLabel),
              if (note != null) DetailsRow.text(icon: LucideIcons.messageSquare, label: 'Napomena', text: note),
              // Transakcija se knjiži odmah, pa je datum današnji
              DetailsRow.text(icon: LucideIcons.calendar, label: 'Datum', text: DateFormatter.date(DateTime.now())),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMD),
          const InfoNote.plain('Novac stiže odmah.'),
        ],
      ),
    ),
  );
  return confirmed ?? false;
}
