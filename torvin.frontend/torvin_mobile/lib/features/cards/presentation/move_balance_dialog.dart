import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Izbor ciljne kartice i potvrda prebacivanja u jednom dijalogu, jer dijalog već pokazuje iznos i obje kartice.
/// Vraća ID izabrane kartice, a `null` kad korisnik odustane. Prva kartica je izabrana, pa izbor nikad nije prazan.
Future<int?> showMoveBalanceDialog(BuildContext context, CardResponse card, List<CardResponse> targets) =>
    showTorvinDialog<int>(context, builder: (_) => _MoveBalanceDialog(card: card, targets: targets));

class _MoveBalanceDialog extends StatefulWidget {
  const _MoveBalanceDialog({required this.card, required this.targets});

  final CardResponse card;
  final List<CardResponse> targets;

  @override
  State<_MoveBalanceDialog> createState() => _MoveBalanceDialogState();
}

class _MoveBalanceDialogState extends State<_MoveBalanceDialog> {
  late int _targetId = widget.targets.first.id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = widget.card;
    final amount = MoneyFormatter.format(card.balance, currency: card.currencyCode);
    return TorvinDialog(
      icon: LucideIcons.arrowLeftRight,
      title: 'Prebaciti $amount?',
      message: 'Cijeli balans kartice ${card.maskedNumber} prelazi na karticu koju izaberete.',
      confirmLabel: 'Prebaci',
      onConfirm: () => Navigator.of(context).pop(_targetId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Na karticu', style: FieldNote.labelStyle(theme)),
          RadioGroup<int>(
            groupValue: _targetId,
            onChanged: (id) => setState(() => _targetId = id!),
            child: Column(
              children: [
                for (final target in widget.targets)
                  RadioListTile<int>(
                    value: target.id,
                    // Red kartice kao u biraču kartice (1k): naziv 14/20/600, "Dostupno" 12/16
                    title: Text(target.label, style: theme.textTheme.titleSmall),
                    subtitle: Text(
                      'Dostupno ${MoneyFormatter.format(target.balance, currency: target.currencyCode)}',
                      style: FieldNote.captionStyle(theme),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
