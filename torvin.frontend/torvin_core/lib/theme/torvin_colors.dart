import 'package:flutter/material.dart';

/// Boje iz dizajn sistema v2 koje `ColorScheme` nema: statusi, sidebar, tabela, grafikoni i kartice.
///
/// Statusna boja ima tri nijanse: `*Dot` je puna (tačka, traka napretka, ikona), `*Text` je tamnija
/// za tekst i iznose na pozadini, a `*Chip` je tekst na tintu jer mora imati kontrast ≥ 4,5:1.
@immutable
class TorvinColors extends ThemeExtension<TorvinColors> {
  const TorvinColors({
    required this.successDot,
    required this.successText,
    required this.successTint,
    required this.successChip,
    required this.warningDot,
    required this.warningText,
    required this.warningTint,
    required this.warningChip,
    required this.errorDot,
    required this.errorText,
    required this.errorTint,
    required this.errorChip,
    required this.neutralTint,
    required this.neutralChip,
    required this.sidebar,
    required this.sidebarText,
    required this.sidebarBorder,
    required this.tableHeader,
    required this.tableZebra,
    required this.charts,
    required this.cardPrimary,
    required this.cardDark,
    required this.cardSlate,
    required this.cardBlocked,
    required this.balanceGradient,
    required this.carouselDot,
    required this.subdued,
    required this.badgeText,
    required this.listDivider,
    required this.errorBorder,
    required this.chartBar,
    required this.dockBorder,
    required this.dockActive,
    required this.dockHighlight,
    required this.dockActiveIcon,
    required this.dockBadgeText,
    required this.toast,
    required this.toastBorder,
    required this.toastText,
    required this.filterClear,
  });

  final Color successDot;
  final Color successText;
  final Color successTint;
  final Color successChip;
  final Color warningDot;
  final Color warningText;
  final Color warningTint;
  final Color warningChip;
  final Color errorDot;
  final Color errorText;
  final Color errorTint;
  final Color errorChip;
  final Color neutralTint;
  final Color neutralChip;
  final Color sidebar;
  final Color sidebarText;
  final Color sidebarBorder;
  final Color tableHeader;
  final Color tableZebra;

  /// Pet boja serija grafikona, redom.
  final List<Color> charts;

  final Color cardPrimary;
  final Color cardDark;
  final Color cardSlate;
  final Color cardBlocked;

  /// Jedini gradijent u dizajnu: kartica ukupnog balansa.
  final List<Color> balanceGradient;

  /// Neaktivna tačka karusela kartica (1b).
  final Color carouselDot;

  /// Prigušena boja iz 1d i 1e: ikona onemogućene brze akcije i isprekidana ivica poziva na dodavanje kartice.
  final Color subdued;

  /// Broj na badgeu sidebara admina (`warningDot` pozadina): tamni u obje teme, kao u AdminSidebar2 i AdminSidebar2Dark.
  final Color badgeText;

  /// Razdjelnik između redova liste (transakcije, kartice). Redovi podataka imaju svjetliji razdjelnik iz teme.
  final Color listDivider;

  /// Ivica kartice greške ispod liste (1s), na podlozi `errorTint`.
  final Color errorBorder;

  /// Stupac grafikona volumena na admin dashboardu (2a), svjetliji od primarne kojom je označen današnji dan.
  final Color chartBar;

  /// Donja navigacija (dock): ivica trake, podloga i ikona aktivnog taba, gornji odsjaj podloge (u svijetloj
  /// temi iste boje kao podloga, pa se ne vidi) i broj na bedžu.
  final Color dockBorder;
  final Color dockActive;
  final Color dockHighlight;
  final Color dockActiveIcon;
  final Color dockBadgeText;

  /// Toast (dizajn v3 §1): taman u obje teme, a u tamnoj ga od pozadine odvaja ivica.
  final Color toast;
  final Color toastBorder;
  final Color toastText;

  /// Krug oko X u uključenom čipu filtera (12 % primarne preko tinta, kao puna boja).
  final Color filterClear;

  static const TorvinColors light = TorvinColors(
    successDot: Color(0xFF2E9E5B),
    successText: Color(0xFF23824A),
    successTint: Color(0xFFE7F4EC),
    successChip: Color(0xFF1F7141),
    warningDot: Color(0xFFD69200),
    warningText: Color(0xFF8F6400),
    warningTint: Color(0xFFFBF2DE),
    warningChip: Color(0xFF7A5500),
    errorDot: Color(0xFFC10007),
    errorText: Color(0xFFC10007),
    errorTint: Color(0xFFFEF2F2),
    errorChip: Color(0xFFC10007),
    neutralTint: Color(0xFFF1F5F9),
    neutralChip: Color(0xFF45556C),
    sidebar: Color(0xFFF5F5F5),
    sidebarText: Color(0xFF262626),
    sidebarBorder: Color(0xFFE2E8F0),
    tableHeader: Color(0xFFF1F5F9),
    tableZebra: Color(0xFFF8FAFC),
    // Dizajn sistem daje paletu grafikona samo za tamnu temu, pa su ovo boje koje već koriste admin ekrani
    charts: [Color(0xFFE7000B), Color(0xFFD69200), Color(0xFF45556C), Color(0xFF2E9E5B), Color(0xFF90A1B9)],
    cardPrimary: Color(0xFFE7000B),
    cardDark: Color(0xFF262626),
    cardSlate: Color(0xFF45556C),
    cardBlocked: Color(0xFF62748E),
    balanceGradient: [Color(0xFF0A0A0A), Color(0xFF262626)],
    carouselDot: Color(0xFFCAD5E2),
    subdued: Color(0xFF90A1B9),
    badgeText: Color(0xFF0A0A0A),
    listDivider: Color(0xFFE2E8F0),
    errorBorder: Color(0xFFFFC9C9),
    chartBar: Color(0xFFFF6467),
    dockBorder: Color(0xFFE2E8F0),
    dockActive: Color(0xFFFEF2F2),
    dockHighlight: Color(0xFFFEF2F2),
    dockActiveIcon: Color(0xFFE7000B),
    dockBadgeText: Color(0xFFFDFDFD),
    filterClear: Color(0xFFF7D5D6),
    toast: Color(0xFF0A0A0A),
    toastBorder: Color(0xFF0A0A0A),
    toastText: Color(0xFFFFFFFF),
  );

  static const TorvinColors dark = TorvinColors(
    successDot: Color(0xFF2E9E5B),
    successText: Color(0xFF4CB332),
    successTint: Color(0xFF0F2A1A),
    successChip: Color(0xFF4CB332),
    warningDot: Color(0xFFD69200),
    warningText: Color(0xFFE5A823),
    warningTint: Color(0xFF2E2410),
    warningChip: Color(0xFFE5A823),
    errorDot: Color(0xFFFF6467),
    errorText: Color(0xFFFF6467),
    errorTint: Color(0xFF2E0F11),
    errorChip: Color(0xFFFF6467),
    neutralTint: Color(0xFF27272A),
    neutralChip: Color(0xFFD4D4D4),
    sidebar: Color(0xFF171717),
    sidebarText: Color(0xFFE5E5E5),
    sidebarBorder: Color(0xFF404040),
    tableHeader: Color(0xFF27272A),
    tableZebra: Color(0xFF1F1F23),
    charts: [Color(0xFFFF6662), Color(0xFFFF9710), Color(0xFF00BCC8), Color(0xFF4CB332), Color(0xFF9499FA)],
    cardPrimary: Color(0xFFE7000B),
    cardDark: Color(0xFF262626),
    cardSlate: Color(0xFF45556C),
    cardBlocked: Color(0xFF62748E),
    balanceGradient: [Color(0xFF18181B), Color(0xFF27272A)],
    carouselDot: Color(0xFF525252),
    subdued: Color(0xFF90A1B9),
    badgeText: Color(0xFF0A0A0A),
    listDivider: Color(0xFF27272A),
    errorBorder: Color(0xFF5C1A1D),
    chartBar: Color(0xFFFF6662),
    dockBorder: Color(0xFF2A2A2E),
    dockActive: Color(0xFF2A2A2E),
    dockHighlight: Color(0xFF37373A),
    dockActiveIcon: Color(0xFFFF6467),
    dockBadgeText: Color(0xFF0A0A0A),
    filterClear: Color(0xFF47161A),
    toast: Color(0xFF18181B),
    toastBorder: Color(0xFF404040),
    toastText: Color(0xFFFFFFFF),
  );

  @override
  TorvinColors copyWith({
    Color? successDot,
    Color? successText,
    Color? successTint,
    Color? successChip,
    Color? warningDot,
    Color? warningText,
    Color? warningTint,
    Color? warningChip,
    Color? errorDot,
    Color? errorText,
    Color? errorTint,
    Color? errorChip,
    Color? neutralTint,
    Color? neutralChip,
    Color? sidebar,
    Color? sidebarText,
    Color? sidebarBorder,
    Color? tableHeader,
    Color? tableZebra,
    List<Color>? charts,
    Color? cardPrimary,
    Color? cardDark,
    Color? cardSlate,
    Color? cardBlocked,
    List<Color>? balanceGradient,
    Color? carouselDot,
    Color? subdued,
    Color? badgeText,
    Color? listDivider,
    Color? errorBorder,
    Color? chartBar,
    Color? dockBorder,
    Color? dockActive,
    Color? dockHighlight,
    Color? dockActiveIcon,
    Color? dockBadgeText,
    Color? toast,
    Color? toastBorder,
    Color? toastText,
    Color? filterClear,
  }) {
    return TorvinColors(
      successDot: successDot ?? this.successDot,
      successText: successText ?? this.successText,
      successTint: successTint ?? this.successTint,
      successChip: successChip ?? this.successChip,
      warningDot: warningDot ?? this.warningDot,
      warningText: warningText ?? this.warningText,
      warningTint: warningTint ?? this.warningTint,
      warningChip: warningChip ?? this.warningChip,
      errorDot: errorDot ?? this.errorDot,
      errorText: errorText ?? this.errorText,
      errorTint: errorTint ?? this.errorTint,
      errorChip: errorChip ?? this.errorChip,
      neutralTint: neutralTint ?? this.neutralTint,
      neutralChip: neutralChip ?? this.neutralChip,
      sidebar: sidebar ?? this.sidebar,
      sidebarText: sidebarText ?? this.sidebarText,
      sidebarBorder: sidebarBorder ?? this.sidebarBorder,
      tableHeader: tableHeader ?? this.tableHeader,
      tableZebra: tableZebra ?? this.tableZebra,
      charts: charts ?? this.charts,
      cardPrimary: cardPrimary ?? this.cardPrimary,
      cardDark: cardDark ?? this.cardDark,
      cardSlate: cardSlate ?? this.cardSlate,
      cardBlocked: cardBlocked ?? this.cardBlocked,
      balanceGradient: balanceGradient ?? this.balanceGradient,
      carouselDot: carouselDot ?? this.carouselDot,
      subdued: subdued ?? this.subdued,
      badgeText: badgeText ?? this.badgeText,
      listDivider: listDivider ?? this.listDivider,
      errorBorder: errorBorder ?? this.errorBorder,
      chartBar: chartBar ?? this.chartBar,
      dockBorder: dockBorder ?? this.dockBorder,
      dockActive: dockActive ?? this.dockActive,
      dockHighlight: dockHighlight ?? this.dockHighlight,
      dockActiveIcon: dockActiveIcon ?? this.dockActiveIcon,
      dockBadgeText: dockBadgeText ?? this.dockBadgeText,
      toast: toast ?? this.toast,
      toastBorder: toastBorder ?? this.toastBorder,
      toastText: toastText ?? this.toastText,
      filterClear: filterClear ?? this.filterClear,
    );
  }

  @override
  TorvinColors lerp(TorvinColors? other, double t) {
    if (other == null) {
      return this;
    }

    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> mixAll(List<Color> a, List<Color> b) => [for (var i = 0; i < a.length; i++) mix(a[i], b[i])];

    return TorvinColors(
      successDot: mix(successDot, other.successDot),
      successText: mix(successText, other.successText),
      successTint: mix(successTint, other.successTint),
      successChip: mix(successChip, other.successChip),
      warningDot: mix(warningDot, other.warningDot),
      warningText: mix(warningText, other.warningText),
      warningTint: mix(warningTint, other.warningTint),
      warningChip: mix(warningChip, other.warningChip),
      errorDot: mix(errorDot, other.errorDot),
      errorText: mix(errorText, other.errorText),
      errorTint: mix(errorTint, other.errorTint),
      errorChip: mix(errorChip, other.errorChip),
      neutralTint: mix(neutralTint, other.neutralTint),
      neutralChip: mix(neutralChip, other.neutralChip),
      sidebar: mix(sidebar, other.sidebar),
      sidebarText: mix(sidebarText, other.sidebarText),
      sidebarBorder: mix(sidebarBorder, other.sidebarBorder),
      tableHeader: mix(tableHeader, other.tableHeader),
      tableZebra: mix(tableZebra, other.tableZebra),
      charts: mixAll(charts, other.charts),
      cardPrimary: mix(cardPrimary, other.cardPrimary),
      cardDark: mix(cardDark, other.cardDark),
      cardSlate: mix(cardSlate, other.cardSlate),
      cardBlocked: mix(cardBlocked, other.cardBlocked),
      balanceGradient: mixAll(balanceGradient, other.balanceGradient),
      carouselDot: mix(carouselDot, other.carouselDot),
      subdued: mix(subdued, other.subdued),
      badgeText: mix(badgeText, other.badgeText),
      listDivider: mix(listDivider, other.listDivider),
      errorBorder: mix(errorBorder, other.errorBorder),
      chartBar: mix(chartBar, other.chartBar),
      dockBorder: mix(dockBorder, other.dockBorder),
      dockActive: mix(dockActive, other.dockActive),
      dockHighlight: mix(dockHighlight, other.dockHighlight),
      dockActiveIcon: mix(dockActiveIcon, other.dockActiveIcon),
      dockBadgeText: mix(dockBadgeText, other.dockBadgeText),
      toast: mix(toast, other.toast),
      toastBorder: mix(toastBorder, other.toastBorder),
      toastText: mix(toastText, other.toastText),
      filterClear: mix(filterClear, other.filterClear),
    );
  }
}

extension TorvinColorsContext on BuildContext {
  /// Boje teme koje `ColorScheme` nema. Tema ih uvijek registruje, pa nikad nisu `null`.
  TorvinColors get torvinColors => Theme.of(this).extension<TorvinColors>()!;
}
