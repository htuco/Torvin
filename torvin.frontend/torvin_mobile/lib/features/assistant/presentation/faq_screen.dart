import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/search_field.dart';

/// Česta pitanja o aplikaciji. Sadržaj je fiksan, jer opisuje kako aplikacija radi.
class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  static const List<(String question, String answer)> entries = [
    (
      'Kako da aktiviram novu karticu?',
      'Poslije dodavanja kartice stiže kod na email. Unesite ga na ekranu aktivacije. Kod važi 15 minuta, a novi možete '
          'tražiti poslije 60 sekundi.',
    ),
    (
      'Kako da blokiram ili prijavim karticu?',
      'Otvorite karticu i izaberite "Blokiraj" ili "Prijavi gubitak". Blokiranu možete sami deblokirati. '
          'Karticu koju je blokirao administrator ne možete sami ni deblokirati ni prijaviti. '
          'Prijavljenu kao izgubljenu ili ukradenu ne možete ponovo koristiti.',
    ),
    (
      'Šta je primarna kartica?',
      'Na nju stiže novac koji vam pošalju u njenoj valuti. Uključuje se na detaljima aktivne kartice.',
    ),
    (
      'Mogu li poništiti poslani novac?',
      'Na detaljima poslane transakcije možete zatražiti poništenje, najviše 30 dana od transakcije. Zahtjev odobrava '
          'administrator.',
    ),
    (
      'Kako da zatražim novac?',
      'U "Zahtjevi za novac" izaberite primaoca i iznos. Kad primalac prihvati i plati, novac stiže na vašu karticu.',
    ),
    (
      'Zašto je trajni nalog pauziran?',
      'Nalog možete pauzirati sami, a sam se pauzira kad kartica s koje se plaća više nije aktivna. Izaberite drugu '
          'karticu ili je deblokirajte, pa nastavite nalog.',
    ),
    (
      'Kako radi QR kod za primanje?',
      'Na detaljima kartice izaberite "QR za primanje". Kod važi 15 minuta, a pošiljalac ga skenira pri slanju novca.',
    ),
    (
      'Kako se računa budžet?',
      'U mjesečni budžet ulaze vaše izvršene uplate drugima koje imaju kategoriju tog budžeta.',
    ),
    (
      'Zaboravio sam lozinku.',
      'Na ekranu prijave izaberite "Zaboravljena lozinka?". Kod za novu lozinku stiže na email i važi 30 minuta.',
    ),
  ];

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final text = _search.toLowerCase();
    final found = [
      for (final (question, answer) in FaqScreen.entries)
        if (question.toLowerCase().contains(text) || answer.toLowerCase().contains(text)) (question, answer),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Česta pitanja')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.spacingLG,
              AppConstants.cardDetailsTop,
              AppConstants.spacingLG,
              AppConstants.spacingMD,
            ),
            child: SearchField.list(hint: 'Pretražite pitanja', onSearch: (value) => setState(() => _search = value)),
          ),
          Expanded(
            child: found.isEmpty
                ? EmptyState.screen(
                    icon: LucideIcons.searchX,
                    title: 'Nema rezultata',
                    message: 'Nema pitanja za „$_search”. Pitajte Vina.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppConstants.spacingLG,
                      0,
                      AppConstants.spacingLG,
                      AppConstants.spacingLG,
                    ).withBottomInset(context),
                    children: [
                      DetailsPanel.list(
                        children: [for (final (question, answer) in found) _Entry(question, answer)],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Pitanje koje dodir otvara u odgovor, sa strelicom koja se okrene.
class _Entry extends StatefulWidget {
  _Entry(this.question, this.answer) : super(key: ValueKey(question));

  final String question;
  final String answer;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return ExpansionTile(
      // Bez linija pri otvaranju, jer razdjelnike crta panel
      shape: const Border(),
      collapsedShape: const Border(),
      onExpansionChanged: (open) => setState(() => _open = open),
      tilePadding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD),
      trailing: Icon(
        _open ? LucideIcons.chevronUp : LucideIcons.chevronDown,
        size: AppConstants.iconSize,
        color: muted,
      ),
      title: Text(widget.question, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppConstants.spacingMD,
        0,
        AppConstants.spacingMD,
        AppConstants.spacingMD,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(widget.answer, style: theme.textTheme.bodyMedium?.copyWith(color: muted))],
    );
  }
}
