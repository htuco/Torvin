import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'system_admin.dart';
import 'user_avatar.dart';

// Dijelovi panela detalja desno od tabele (2d), zajednički za sve ekrane s detaljima

/// Kartica sadržaja i panela (v3): zaobljenje 12, ivica i bez sjene. Sadržaj je unutar ivice i odsječen po
/// zaobljenju (kao `overflow:hidden`), pa skrolovan tekst ne prelazi preko ivice kartice.
class PanelCard extends StatelessWidget {
  const PanelCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.adminRadius),
        border: Border.all(color: scheme.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.borderWidthThin),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppConstants.adminRadius - AppConstants.borderWidthThin),
          child: child,
        ),
      ),
    );
  }
}

/// Detalji koji se nisu učitali: poruka, ponovni pokušaj i X, da se panel može zatvoriti i bez podataka.
class PanelError extends StatelessWidget {
  const PanelError({super.key, required this.error, required this.onRetry, required this.onClose});

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: Stack(
        children: [
          ErrorState(title: 'Detalji nisu učitani', message: ApiException.messageOf(error), onRetry: onRetry),
          Positioned(
            top: AppConstants.detailsPanelPadding,
            right: AppConstants.detailsPanelPadding,
            child: PanelCloseButton(onPressed: onClose),
          ),
        ],
      ),
    );
  }
}

/// Zaglavlje panela koji samo čita: ikona u krugu tinta primarne, naslov 18/24 sa statusom ispod i X (2d).
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    this.icon,
    this.avatar,
    required this.title,
    required this.onClose,
    this.status,
    this.starred = false,
  });

  /// Ikona u krugu, ili slika osobe ([avatar]).
  final IconData? icon;
  final Widget? avatar;
  final String title;
  final Widget? status;
  final VoidCallback onClose;

  /// Naslov je ime administratora sistema.
  final bool starred;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          avatar ??
              Container(
                width: AppConstants.detailsPanelIconSize,
                height: AppConstants.detailsPanelIconSize,
                decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, size: AppConstants.iconSize, color: scheme.primary),
              ),
          const SizedBox(width: AppConstants.detailsPanelIconGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StarredName(name: Text(title, style: theme.textTheme.titleLarge), starred: starred),
                if (status case final status?) ...[const SizedBox(height: AppConstants.spacingXS), status],
              ],
            ),
          ),
          PanelCloseButton(onPressed: onClose),
        ],
      ),
    );
  }
}

/// Dugmad na dnu panela koja otvaraju povezan zapis na drugom ekranu.
class PanelLinks extends StatelessWidget {
  const PanelLinks({super.key, required this.children, this.last = true});

  /// Dva dugmeta s ikonom staju jedno do drugog tek s užim bočnim paddingom.
  static final ButtonStyle pairStyle = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow),
  );

  final List<Widget> children;

  /// Red iznad drugog reda dugmadi je 8 od njega, a zadnji 20 od dna panela.
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.detailsPanelPadding,
        0,
        AppConstants.detailsPanelPadding,
        last ? AppConstants.detailsPanelPadding : AppConstants.spacingSM,
      ),
      child: Row(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: AppConstants.spacingSM),
            Expanded(child: child),
          ],
        ],
      ),
    );
  }
}

/// Tabovi ispod zaglavlja panela (2d, "Kartice (2)" i "Transakcije"): aktivan je 600 u boji greške s crtom 2 primarne
/// ispod, a neaktivan 500 sekundaran.
class PanelTabs extends StatelessWidget {
  const PanelTabs({super.key, required this.labels, required this.current, required this.onChanged});

  final List<String> labels;
  final int current;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.detailsPanelPadding),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed) ...[
            if (index > 0) const SizedBox(width: AppConstants.detailsTabGap),
            _PanelTab(label: label, active: index == current, onTap: () => onChanged(index)),
          ],
        ],
      ),
    );
  }
}

class _PanelTab extends StatelessWidget {
  const _PanelTab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: AppConstants.detailsTabPadding,
        // Crta preko donjeg ruba (kao inset sjena u 2d), da aktivan tab ne bude viši od neaktivnog
        foregroundDecoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? scheme.primary : Colors.transparent,
              width: AppConstants.detailsTabIndicator,
            ),
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? scheme.error : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Mreža podataka u sekciji ispod zaglavlja panela.
class PanelSection extends StatelessWidget {
  const PanelSection({super.key, required this.title, required this.items, this.first = true});

  final String title;
  final List<InfoItem> items;

  /// Vidi `PanelContentSection.first`.
  final bool first;

  @override
  Widget build(BuildContext context) => PanelContentSection(
    title: title,
    first: first,
    child: InfoGrid(items: items),
  );
}

/// Sekcija ispod zaglavlja panela: naslov 13/16 600 kao "Posljednje transakcije" u 2d, 8 do sadržaja.
class PanelContentSection extends StatelessWidget {
  const PanelContentSection({super.key, required this.title, required this.child, this.first = false});

  final String title;
  final Widget child;

  /// Prva sekcija je 16 od zaglavlja. Sljedeća nema gornji padding: prethodna završava s 12 + 4, pa je između
  /// njih 16, kao u 2d.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.detailsPanelPadding,
        first ? AppConstants.spacingMD : 0,
        AppConstants.detailsPanelPadding,
        AppConstants.spacingXS,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              height: AppConstants.detailsSectionTitleLineHeight / theme.textTheme.bodySmall!.fontSize!,
            ),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          child,
          const SizedBox(height: AppConstants.spacingRow),
        ],
      ),
    );
  }
}

class InfoItem {
  const InfoItem(this.label, this.value, {this.wide = false, this.strong = false, this.starred = false})
    : person = null,
      photoKey = null;

  /// Vrijednost je osoba, sa svojom slikom. `value` smije imati i dodatak iza imena (kartica), pa se ime šalje posebno.
  const InfoItem.person(
    this.label,
    this.value, {
    required this.photoKey,
    String? person,
    this.wide = false,
    this.starred = false,
  }) : person = person ?? value,
       strong = false;

  final String label;
  final String value;

  /// Preko obje kolone (razlog, napomena).
  final bool wide;

  /// Iznos: 14/600 kao "Ukupan balans" u 2d.
  final bool strong;

  final String? person;
  final String? photoKey;

  /// Vrijednost je ime administratora sistema.
  final bool starred;
}

/// Mreža dvije kolone iz 2d: labela 13/18 sekundarna iznad vrijednosti 13/18 500, razmak 12 između redova i 16
/// između kolona. Široka stavka zauzima cijeli red.
class InfoGrid extends StatelessWidget {
  const InfoGrid({super.key, required this.items});

  final List<InfoItem> items;

  @override
  Widget build(BuildContext context) {
    final rows = <List<InfoItem>>[];
    for (final item in items) {
      if (item.wide || rows.isEmpty || rows.last.length == 2 || rows.last.first.wide) {
        rows.add([item]);
      } else {
        rows.last.add(item);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: AppConstants.spacingRow),
          if (row.first.wide)
            _InfoCell(info: row.first)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _InfoCell(info: row.first)),
                const SizedBox(width: AppConstants.detailsGridColumnGap),
                Expanded(child: row.length == 2 ? _InfoCell(info: row.last) : const SizedBox.shrink()),
              ],
            ),
        ],
      ],
    );
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({required this.info});

  final InfoItem info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;
    final value = StarredName(
      name: Text(
        info.value,
        style: info.strong ? theme.textTheme.titleSmall : text?.copyWith(fontWeight: FontWeight.w500),
      ),
      starred: info.starred,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(info.label, style: text?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        if (info.person case final person?) PersonName(name: person, photoKey: info.photoKey, child: value) else value,
      ],
    );
  }
}

/// X zatvara panel: kućica 36 s ivicom i zaobljenjem 12, ikona 18 (2d).
class PanelCloseButton extends StatelessWidget {
  const PanelCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: 'Zatvori detalje',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppConstants.detailsPanelCloseSize),
        minimumSize: const Size.square(AppConstants.detailsPanelCloseSize),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      icon: Icon(LucideIcons.x, size: AppConstants.iconSize, color: scheme.onSurface),
    );
  }
}
