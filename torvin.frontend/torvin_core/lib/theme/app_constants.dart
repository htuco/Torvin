import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Razmaci, zaobljenja, visine i sjene iz dizajn sistema v2.
class AppConstants {
  AppConstants._();

  /// Ikona ↔ tekst.
  static const double spacingXS = 4;

  /// Labela ↔ polje.
  static const double spacingSM = 8;

  /// Unutar reda liste.
  static const double spacingRow = 12;

  /// Padding kartice na mobilnoj.
  static const double spacingMD = 16;

  /// Margina ekrana i razmak između sekcija.
  static const double spacingLG = 24;

  /// Padding panela na desktopu.
  static const double spacingXL = 32;

  /// Kartica i dijalog.
  static const double radiusCard = 20;

  /// Dugme, input i odabrana stavka.
  static const double radiusControl = 14;

  /// Male ikone i logo.
  static const double radiusIcon = 12;

  /// Mreža i trake grafikona.
  static const double radiusGrid = 8;

  /// Chip, avatar.
  static const double radiusFull = 9999;

  static const double borderWidthThin = 1;
  static const double borderWidthMedium = 2;

  /// Dugme i input na mobilnoj.
  static const double buttonHeight = 48;
  static const double buttonHeightDesktop = 40;

  static const double topBarHeight = 56;
  static const double sidebarWidth = 244;
  static const double sidebarItemHeight = 34;
  static const double avatarSize = 32;
  static const double statusDotSize = 8;
  static const double chipHeight = 28;

  /// Kompaktan chip statusa u tabelama i panelima admina (2a, 2d): visina 24, padding 10, tekst 12.
  static const double chipHeightCompact = 24;
  static const double chipPaddingCompact = 10;

  /// Tačka ili ikona ↔ riječ u čipu (status, filter).
  static const double chipGap = 6;
  static const double iconSize = 18;

  /// Kućica koda iz emaila (OTP).
  static const double otpBoxWidth = 48;
  static const double otpBoxHeight = 56;
  static const double otpBoxWidthLarge = 50;
  static const double otpBoxHeightLarge = 60;
  static const double otpCursorHeight = 26;

  /// Toast (dizajn v3 §1): pločica s paddingom 14/16 i zaobljenjem 16, krug 28 s ikonom 16, 12 do teksta. Na širokom
  /// ekranu nije šira od 420.
  static const double radiusToast = 16;
  static const EdgeInsets toastPadding = EdgeInsets.symmetric(vertical: 14, horizontal: 16);
  static const double toastIconBox = 28;
  static const double toastIconSize = 16;
  static const double toastMaxWidth = 420;
  static const EdgeInsets toastInset = EdgeInsets.fromLTRB(16, 5, 16, 14);
  static const BoxShadow toastShadow = BoxShadow(color: Color(0x400F172A), offset: Offset(0, 12), blurRadius: 28);

  /// Ikona uz grešku ispod polja.
  static const double fieldNoteIconSize = 14;

  /// Ikona praznog stanja: kvadrat 64 s ikonom 28.
  static const double emptyIconBox = 64;
  static const double emptyIconSize = 28;

  /// Ikona greške: kvadrat 56 s ikonom 24.
  static const double errorIconBox = 56;
  static const double errorIconSize = 24;

  /// Najveća širina poruke praznog stanja.
  static const double emptyMessageWidth = 240;

  /// Standard filtera (dizajn v3 §6): segmenti 36 sa zaobljenjem 10 u okviru s paddingom 4 i razmakom 2, bedž na
  /// dugmetu "Filteri" 18, X u uključenom čipu u krugu 22 koji je 6 od ivice, a brzi izbor u sheetu visok 40.
  static const double segmentInset = 4;
  static const double segmentGap = 2;
  static const double segmentHeight = 36;
  static const double segmentRadius = 10;
  static const BoxShadow segmentShadow = BoxShadow(color: Color(0x1F0F172A), offset: Offset(0, 1), blurRadius: 3);
  static const double filterBadgeSize = 18;
  static const double filterClearSize = 22;
  static const double filterClearInset = 8;
  static const double filterIconSize = 16;
  static const double filterClearIconSize = 12;
  static const double filterChipStart = 12;
  static const double filterChipEnd = 10;
  static const double searchIconStart = 14;
  static const double searchIconGap = 6;
  static const double filterSheetGap = 20;
  static const double filterPillHeight = 40;
  static const double closeButtonSize = 40;

  /// Filter čip iznad liste.
  static const double filterChipHeight = 36;
  static const double filterChipPadding = 14;

  /// Ikona u redu liste (historija transakcija): kvadrat 40 s ikonom 20.
  static const double listIconBox = 40;
  static const double listIconSize = 20;

  /// Ikona pločice akcije u detaljima kartice.
  static const double actionTileIconSize = 22;

  /// Ikona dijaloga: kvadrat 48 s ikonom 22.
  static const double dialogIconBox = 48;
  static const double dialogIconSize = 22;
  static const double dialogMaxWidth = 440;

  /// DS v2: pozadina iza dijaloga se zatamni filterom svjetline, bez providnog sloja.
  static const double dialogBackdropBrightness = 0.42;

  /// DS v2: sjena kartice i panela `0 1 4`, 6 % crne.
  static const BoxShadow cardShadow = BoxShadow(color: Color(0x0F000000), offset: Offset(0, 1), blurRadius: 4);

  /// DS v2: sjena dijaloga `0 8 24`, 10 % crne.
  static const BoxShadow dialogShadow = BoxShadow(color: Color(0x1A000000), offset: Offset(0, 8), blurRadius: 24);

  /// Bottom sheet (1q): gornji uglovi 24, ručica 40×4, sadržaj 12 od vrha, 24 sa strane i 32 do dna, a sjena je
  /// sjena dijaloga okrenuta prema gore.
  static const double radiusSheet = 24;
  static const double sheetHandleWidth = 40;
  static const double sheetHandleHeight = 5;
  static const EdgeInsets sheetPadding = EdgeInsets.fromLTRB(spacingLG, 12, spacingLG, 36);
  static const BoxShadow sheetShadow = BoxShadow(color: Color(0x1A000000), offset: Offset(0, -8), blurRadius: 24);

  /// Višeredno polje (obrazloženje u 1q) je visoko najmanje 72.
  static const double multilineFieldMinHeight = 72;

  /// Naslov sheeta 20/28, a podnaslov je 4 ispod njega.
  static const double sheetTitleSize = 20;
  static const double sheetTitleLineHeight = 28;

  /// QR za primanje (task 68): kod 212 na bijeloj podlozi s paddingom 16, pa odbrojavanje i "Novi kod". Zadnji minut
  /// je u boji upozorenja, a kucanje iznosa traži novi kod poslije 600 ms.
  static const double qrSize = 212;
  static const double qrFrameSize = qrSize + 2 * spacingMD;
  static const double qrPanelPadding = 20;
  static const double receiveCardRowHeight = 80;
  static const double receiveBadgePadding = 6;
  static const double countdownIconSize = 16;
  static const double countdownIconGap = 6;
  static const double countdownBarHeight = 3;
  static const double countdownSkeletonWidth = 110;
  static const double fieldClearSize = 24;
  static const double fieldClearIconSize = 14;
  static const Duration receiveCodeWarning = Duration(minutes: 1);
  static const Duration receiveCodeTypingDelay = Duration(milliseconds: 600);

  /// Visina malog dugmeta ("Pokušaj ponovo" u sekciji ekrana).
  static const double compactButtonHeight = 40;

  /// Ikona u malom dugmetu 40 ("Pokušaj ponovo" u sekciji ekrana, DS).
  static const double compactButtonIconSize = 14;

  /// Omiljeni primalac u redu iznad pretrage (1k): pločica 56 s avatarom 48 i imenom 6 ispod.
  static const double favoriteTileWidth = 56;
  static const double favoriteAvatarSize = 48;
  static const double favoriteNameGap = 6;

  /// Donja navigacija (dock): traka 68 koja pluta 12 od bočnih ivica i 8 iznad sistemskog donjeg ruba, padding 6,
  /// radius 26. Tabovi su visine 56 i radiusa 20, s razmakom 4, ikonom 20 i tekstom 11/14 koji je 4 ispod nje.
  static const double dockHeight = 68;
  static const double dockMargin = 12;
  static const double dockBottomGap = 8;
  static const double dockPadding = 6;
  static const double dockRadius = 26;
  static const double dockTabRadius = 20;
  static const double dockTabGap = 4;
  static const double dockIconSize = 20;
  static const double dockLabelSize = 11;
  static const double dockLabelLineHeight = 14;
  static const Duration dockSlideDuration = Duration(milliseconds: 250);

  /// Broj nepročitanih na tabu Obavijesti: 18 s prstenom 2 u boji trake izvan njega, gornji desni ugao 6 iznad i 9
  /// desno od ikone, tekst 11/18 700. Iznad 99 piše "99+".
  static const double tabBadgeSize = 18;
  static const double tabBadgeBorder = 2;
  static const double tabBadgePadding = 5;
  static const double tabBadgeTop = -6;
  static const double tabBadgeRight = -9;
  static const int tabBadgeMax = 99;

  /// Početna (1b): avatar u zaglavlju 44, pločica brze akcije 56, kartica u karuselu 300 (najveća širina koju paket
  /// kartice crta), tačke karusela 6 s razmakom 6 (aktivna 20 široka) i valuta ukupnog balansa 20 uz iznos 36.
  static const double greetingAvatarSize = 44;
  static const double quickActionSize = 56;
  static const double carouselCardWidth = 300;
  static const double carouselDotSize = 6;
  static const double carouselDotGap = 6;
  static const double carouselDotActiveWidth = 20;
  static const double balanceCurrencySize = 20;

  /// Kartice napretka na Početnoj (1b, Štednja i Budžet) i traka napretka: traka visoka 8
  /// sa zaobljenjem 4, iznos 16/600.
  static const double progressBarHeight = 8;
  static const double progressBarRadius = 4;

  /// Gradijent kartice balansa (1b: `linear-gradient(135deg, … 0%, … 70%)`). CSS 135° je pravac dolje desno pod 45°
  /// bez obzira na oblik kartice, a druga boja počinje na 70 %.
  static const double balanceGradientAngle = math.pi / 4;
  static const double balanceGradientEndStop = 0.7;

  /// Prazna stanja Početne (1d). Poziv na dodavanje kartice: isprekidana ivica 1,5 (crtica i razmak 3 debljine, kao
  /// `dashed` u browseru), ikona 56 s ikonom 24, poruka najviše 260 i "+" 18 u dugmetu. Prazne transakcije: ikona 48
  /// s ikonom 22.
  static const double dashedBorderWidth = 1.5;
  static const double dashLength = 4.5;
  static const double promptIconBox = 56;
  static const double promptIconSize = 24;
  static const double promptMessageWidth = 260;
  static const double buttonIconSize = 18;
  static const double emptyCardIconBox = 48;
  static const double emptyCardIconSize = 22;

  /// Avatar u redu transakcije (v3 §1) i zaglavlje grupe 12/16.
  static const double transactionRowAvatar = 42;

  /// Prsten napretka i pločica Usluga na Početnoj (v3 §3).
  static const double ringWidth = 4;
  static const double ringDash = 4;
  static const double progressCardGap = 12;
  static const double serviceIconGap = 10;
  static const double transactionRowPadding = 10;
  /// Panel zadnjih transakcija na Početnoj: zaglavlje prve grupe 14 od vrha, a zadnji red 18 od dna.
  static const EdgeInsets homeListPadding = EdgeInsets.only(top: 2, bottom: 8);

  /// Razmak sekcija na Početnoj ispod "Moje kartice".
  static const double homeSectionGap = 48;

  /// Profil (v3 §8): avatar 96 s prstenom 4 i inicijalima 32, rub dugmeta kamere 3, segment teme 44×34 i odjava 52.
  static const double profileAvatarSize = 96;
  static const double profileInitialsSize = 32;
  static const double avatarRing = 4;
  static const double cameraBorder = 3;
  static const double themeSegmentWidth = 44;
  static const double themeSegmentHeight = 34;
  static const double signOutHeight = 52;

  /// Logo mreže na kartici (320) i na maloj pločici desktopa (44×30).
  static const double cardNetworkLogoHeight = 22;
  static const double thumbNetworkLogoHeight = 11;

  /// Kontakt kartica omiljenog: slika 56 lijevo od imena.
  static const double contactAvatarSize = 56;
  static const double contactInitialsSize = 18;
  static const Duration sheetSlideDuration = Duration(milliseconds: 250);

  /// Početna: strana karusela stoji 10 s, a prelazi za 400 ms.
  static const Duration homeSlideInterval = Duration(seconds: 10);
  static const Duration homeSlideDuration = Duration(milliseconds: 400);

  /// Pregled budžeta (v3 §10): prsten 96 debljine 10.
  static const double overviewRingSize = 96;
  static const double overviewRingWidth = 10;
  static const double overviewAmountLineHeight = 32;
  static const double summaryPadding = 20;
  static const double dialCodeGap = 10;

  /// Admin okvir (v3 `ADMIN-SHELL.md`): kartica zaobljenja 12, stavka menija 8 s ikonom 17, dugme trake 34.
  static const double adminRadius = 12;
  static const double navRadius = 8;
  static const double navIconSize = 17;
  static const double topBarButton = 34;
  static const double kpiLabelIconSize = 15;
  static const double headerActionHeight = 36;
  static const double headerActionRadius = 9;
  static const double adminChipHeight = 20;
  static const double adminChipRadius = 6;
  static const EdgeInsets pendingQueuePadding = EdgeInsets.fromLTRB(20, 18, 20, 6);

  /// Pojavljivanje sekcije: 250 ms, priđe 12 odozdo.
  static const Duration appearDuration = Duration(milliseconds: 250);
  static const double appearOffset = 12;
  static const double serviceIconBox = 38;
  static const double servicePadding = 14;

  /// Red liste transakcija (1b, 1g, 1o): naslov i iznos 15 s visinom reda 20.
  static const double listRowLineHeight = 20;

  /// Link "Sve ›" u zaglavlju sekcije: strelica 14, razmak 2 od teksta.
  static const double seeAllIconSize = 14;
  static const double seeAllIconGap = 2;

  /// Sporedna akcija praznog stanja: obrubljeno dugme 44 ("Ukloni filtere", 1o i 1r) i kompaktno dugme 40 iz DS-a,
  /// oba s paddingom 20 i tekstom 14.
  static const double secondaryActionHeight = 44;
  static const double secondaryActionPadding = 20;

  /// Akcija praznog stanja admina (2b, 2e): dugme 40 s paddingom 16.
  static const double adminActionPadding = 16;

  /// Kartica greške ispod liste (1s): red naslova i "Pokušaj" visine 20, a ikona 2 niže da stoji uz prvi red.
  static const double alertRowLineHeight = 20;
  static const double alertIconOffset = 2;

  /// Zaglavlje podekrana mobilne (dizajn v3 §1): naslov 18/600 u sredini i chevron 22 u kvadratu 44. Dugme nazad i
  /// desna akcija su 24 od ivice, kao sadržaj, pa je mjesto za dugme nazad široko 92 (24 + 44 + 24).
  static const double subpageBackIconSize = 22;
  static const double subpageLeadingWidth = 92;

  /// Desna akcija zaglavlja: ikona 22 u kvadratu 44.
  static const double subpageActionSize = 44;
  static const double subpageActionIconSize = 22;
  static const double subpageActionInset = spacingLG;

  /// Skeleton učitavanja (DS "Učitavanje", 1s): blok 88, a red ima kvadrat 40, linije 12 i 10 (zaobljenja 8 i 5)
  /// s razmakom 6 i iznos 12 desno. Širine se smjenjuju po redu: naslov i podnaslov kao dio širine, iznos u pikselima.
  static const double skeletonBlockHeight = 88;
  static const double skeletonLineHeight = 12;
  static const double skeletonSubLineHeight = 10;
  static const double skeletonSubLineRadius = 5;
  static const double skeletonLineGap = 6;
  static const List<(double, double, double)> skeletonRowWidths = [(0.7, 0.4, 64), (0.55, 0.35, 56)];

  /// Redova skeletona u listi: toliko (40 + razmak 12) popuni listu na telefonu iz dizajna (844), a na nižem ekranu se
  /// višak odreže.
  static const int skeletonListRows = 8;

  /// Status u redu liste (1o): tačka 7 uz riječ 12/500, a kad pređe u novi red, 2 ispod vremena.
  static const double statusLabelDotSize = 7;
  static const double statusRowGap = 2;

  /// Lice kartice (dizajn v3 §2): zaobljenje 18, sjena `0 14 30`; mala kartica 48×32 zaobljenja 7. U snopu svaka
  /// viri 72, a raširene su jedna ispod druge s razmakom 16.
  static const double cardFaceRadius = 18;
  static const BoxShadow cardFaceShadow = BoxShadow(color: Color(0x2E0F172A), offset: Offset(0, 14), blurRadius: 30);
  static const double miniCardWidth = 48;
  static const double miniCardHeight = 32;
  static const double miniCardRadius = 7;
  static const double walletStep = 72;

  /// Snop se pri otvaranju ekrana raširi s 40 na 72. Povlačenje nadolje razmiče kartice za trećinu povučenog.
  static const double walletClosedStep = 40;
  static const double walletPullFactor = 1 / 3;
  static const double walletSummarySkeletonWidth = 200;
  static const double balanceRowHeight = 52;
  static const Duration walletSpreadDuration = Duration(milliseconds: 350);

  /// Let kartice na njene detalje. Sekcije ispod nje priđu odozdo, svaka sljedeća 12 dalje od prethodne.
  static const Duration cardOpenDuration = Duration(milliseconds: 350);
  static const double cardSectionRise = 12;
  static const int cardSectionRiseSteps = 8;
  static const BoxShadow walletShadow = BoxShadow(color: Color(0x1A0F172A), offset: Offset(0, -6), blurRadius: 16);

  /// Zaglavlje taba (v3 §1): naslov 30/38.
  static const double tabTitleSize = 30;
  static const double tabTitleLineHeight = 38;

  /// Detalji kartice (§5): sadržaj 14 ispod zaglavlja, sekcija 44 iznad naslova i 20 ispod, pločica primarne 40.
  static const double cardDetailsTop = 14;
  static const double cardSectionGap = 44;
  static const double cardSectionTitleGap = 20;
  static const double primaryIconBox = 40;
  static const double primarySwitchPadding = 10;
  static const double copyIconSize = 16;
  static const double panelInset = 4;

  /// "Raspoloživo" na detaljima kartice: iznos 30/38 s valutom 16.
  static const double availableAmountSize = 30;
  static const double availableAmountLineHeight = 38;
  static const double availableCurrencySize = 16;
  static const double availableHeight = 56;
  static const double cardActionSkeletonWidth = 72;

  /// Na širokom ekranu kartica ne raste preko ovoga, da ne zauzme cijeli prikaz.
  static const double cardFaceMaxWidth = 400;

  /// Strane karusela na Početnoj (balans i novosti) imaju omjer slika novosti, pa se slika ne odsijeca.
  static const double homeSlideRatio = 16 / 9;

  /// Prazna lista kartica (1i): isprekidana kartica 240×148 s ikonom 32, naslov 24 ispod nje.
  static const double noCardsWidth = 240;
  static const double noCardsHeight = 148;
  static const double noCardsIconSize = 32;
  static const double noCardsTitleGap = 24;

  /// Podekran (1g, 1k, 1p): sadržaj 4 ispod zaglavlja. Na detaljima kartice (1g) je 20 između blokova (kartica,
  /// pločice, podaci, historija).
  static const double detailsTopPadding = 4;
  static const double detailsBlockGap = 20;

  /// Dugme u zaglavlju taba: kvadrat 44.
  static const double headerButtonSize = 44;
  static const double headerButtonIconSize = 20;

  /// Čip filtera s ikonom (Period, Kartica, Iznos u 1o): padding 12, ikona i strelica 13.
  static const double filterChipIconPadding = 12;
  static const double filterChipIconSize = 13;

  /// Prazno stanje i greška preko cijelog ekrana (1i, 1j, 1n, 1r): naslov 20/28, poruka do 280, a glavno dugme je 20
  /// ispod poruke (ostala 16). Sadržaj je podignut donjim razmakom 48 (1i, 1j) ili 64 (1n, 1r).
  static const double screenStateTitleSize = 20;
  static const double screenStateTitleLineHeight = 28;
  static const double screenStateMessageWidth = 280;

  /// Poruka praznog stanja admina (2b, 2e) je šira: do 420.
  static const double adminStateMessageWidth = 420;

  /// Šira poruka stanja u tabeli transakcija (2h, 2i).
  static const double adminWideStateMessageWidth = 440;
  static const double screenStatePrimaryActionGap = 20;
  static const double screenStateBottomInset = 48;
  static const double screenStateBottomInsetLarge = 64;

  /// Birač kartice u novoj transakciji (1k): red 60 s minijaturom kartice 40×28 (zaobljenje 8) i strelicom 20.
  static const double cardPickerHeight = 60;
  static const double cardThumbnailWidth = 40;
  static const double cardThumbnailHeight = 28;
  static const double pickerChevronSize = 20;

  /// Kartica iznosa (1k): valuta u pilu 36 i brze sume 32, oba s paddingom 12.
  static const double currencyPillHeight = 36;
  static const double quickAmountHeight = 32;
  static const double amountPillPadding = 12;

  /// Izabran primalac (1k): red 56 s ivicom 2 i paddingom 14, avatar 32 s inicijalima 12. Omiljeni u redu ispod
  /// imaju inicijale 14.
  static const double selectedRecipientHeight = 56;
  static const double selectedRecipientPadding = 14;
  static const double recipientInitialsSize = 12;
  static const double favoriteInitialsSize = 14;

  /// Savjet bez podloge (1l): ikona 18, pa 10 do teksta 13/18.
  static const double hintIconGap = 10;

  /// Zaglavna kartica detalja transakcije (1p): avatar 56 s inicijalima 18 i iznos 32/40.
  static const double transactionAvatarSize = 56;
  static const double transactionInitialsSize = 18;
  static const double transactionAmountSize = 32;
  static const double transactionAmountLineHeight = 40;

  /// Admin okvir (AdminSidebar2, AdminTopBar2): logo 10 od naziva, grupe 20 jedna od druge, naslov grupe 8 iznad
  /// prve stavke (padding 6 + razmak stavki 2), stavke 2 jedna od druge.
  static const double sidebarLogoGap = 10;
  static const double sidebarGroupGap = 20;
  static const double sidebarGroupLabelGap = 6;
  static const double sidebarItemGap = 2;

  /// Badge broja u stavci sidebara (AdminSidebar2, "Poništenja"): najmanje 22×20, padding 6, zaobljenje 12, broj 11/20.
  static const double sidebarBadgeHeight = 20;
  static const double sidebarBadgePadding = 6;

  /// Sadržaj ekrana admina (2d): padding 24 gore i dolje, 32 lijevo i desno, a 20 između zaglavlja i sadržaja.
  static const EdgeInsets adminContentPadding = EdgeInsets.symmetric(vertical: spacingLG, horizontal: adminGutter);
  static const double adminGutter = 28;
  static const double adminSectionGap = 20;

  /// Panel detalja admina (2d): padding 20, ikona zaglavlja 56 pa 14 do naslova, X 36, mreža 12 između redova i 16
  /// između kolona.
  static const double detailsPanelPadding = 20;
  static const double detailsPanelIconSize = 56;
  static const double detailsPanelIconGap = 14;
  static const double detailsPanelCloseSize = 36;
  static const double detailsGridColumnGap = 16;

  /// Ikona u dugmadima akcija panela detalja (2d "Uredi", "Blokiraj").
  static const double detailsActionIconSize = 16;

  /// Naslov sekcije panela detalja (2d "Posljednje transakcije"): 13/16, 8 do sadržaja.
  static const double detailsSectionTitleLineHeight = 16;

  /// Greška servera u dijalogu admina (2f): kutija s paddingom 10/14, ikona 18 pa 10 do teksta 13/18.
  static const EdgeInsets dialogErrorPadding = EdgeInsets.symmetric(vertical: 10, horizontal: 14);
  static const double dialogErrorIconGap = 10;

  /// Tabela admina (2d): zaglavlje 36 (padding 10 + linija 16) plus ivica gore i dolje, red 52 plus donja ivica,
  /// ćelija 16 od ivice. Paginacija ima dugmad 32 (zadnja stranica 40) s razmakom 4 i strelice 13 (veličina teksta
  /// paginacije), a panel detalja desno je širok 432.
  static const double tableHeaderHeight = 36 + 2 * borderWidthThin;
  static const double tableRowHeight = 52 + borderWidthThin;
  static const double tableCellPadding = 16;
  static const double paginationButtonSize = 32;
  static const double paginationWideButtonWidth = 40;
  static const double paginationIconSize = 13;
  static const double detailsPanelWidth = 432;

  /// Polja filtera admina (2d, 2e, 2g): ikona lijevo 12 od ivice i 8 od teksta (lupa 18, kalendar 16), a strelica
  /// padajuće liste i X za brisanje 14, 12 od desne ivice.
  static const double filterPeriodIconSize = 16;
  static const double filterTrailingIconSize = 14;

  /// Širine filtera admina: status 160 (2d "Svi statusi"), a period 172 (2g), da stane "dd.MM.yyyy – dd.MM.yyyy".
  static const double filterStatusWidth = 160;
  static const double filterPeriodWidth = 172;

  /// Kartica filtera Transakcija (2g): labela 12/16 i 6 do polja, status 120, tip 136, dva polja iznosa zajedno 172 s 6
  /// oko crtice. Period je jedno polje umjesto dva od 124 s razmakom 12, pa ima njihovu širinu. Ispod 1000 se filteri
  /// prelome u dva reda, da pretraga ostane čitljiva na prozoru 1280.
  static const double filterLabelGap = 6;
  static const double filterCardStatusWidth = 120;
  static const double filterCardTypeWidth = 136;
  static const double filterCardAmountWidth = 172;
  static const double filterCardPeriodWidth = 260;
  static const double filterCardBreakpoint = 1000;

  /// Audit trag ima četiri filtera: akcija i vrsta zapisa po 192, da stane najduži naziv. Ispod 840 (otvoren panel)
  /// filteri su u dva reda po dva.
  static const double filterAuditWidth = 192;
  static const double filterAuditBreakpoint = 840;

  /// Red "Aktivni filteri" (2h, 2i): čip 32 s paddingom 12 lijevo i 10 desno, 8 između čipova.
  static const double activeFilterChipHeight = 32;
  static const EdgeInsets activeFilterChipPadding = EdgeInsets.only(left: 12, right: 10);

  /// Dashboard admina (2a): sekcije 16 jedna od druge, prekidač perioda (okvir s paddingom 3, segmenti 32 visine
  /// s paddingom 14, zaobljenje 9, 2 između njih).
  static const double dashboardGap = 16;
  static const double rangeToggleInset = 3;
  static const double rangeToggleGap = 2;
  static const double rangeSegmentHeight = 28;
  static const double rangeSegmentPadding = 14;
  static const double rangeSegmentRadius = 6;

  /// Obavijesti admina: slika u tabeli 56×40, u panelu visine 200, a forma je dijalog od 720 s kolonom slike 240×160.
  static const double newsThumbWidth = 56;
  static const double newsThumbHeight = 40;
  static const double newsPanelImageHeight = 200;
  static const double newsDialogMaxWidth = 720;
  static const double newsFormImageWidth = 240;
  static const double newsFormImageHeight = 160;

  /// Zbirovi izvještaja: uži od kartice, da iznos ostane blizu naziva grupe.
  static const double reportPreviewMaxWidth = 640;

  /// KPI kartica (v3 §5): padding 16/20, 10 između redova, siva ikona 15 uz naziv, vrijednost 26/30.
  static const EdgeInsets kpiCardPadding = EdgeInsets.symmetric(vertical: 16, horizontal: 20);
  static const double kpiCardGap = 10;
  static const double kpiValueSize = 26;
  static const double kpiValueLineHeight = 30;

  /// Grafikon volumena (2a): kartica s paddingom 20/24, visina crteža 160, Y osa 40 široka i 12 od stupaca, stupci
  /// 6 jedan od drugog sa zaobljenjem 4 gore, oznake osa 11/12, a tooltip s paddingom 6/12 i zaobljenjem 12.
  static const EdgeInsets chartCardPadding = EdgeInsets.symmetric(vertical: 20, horizontal: 24);
  static const double chartHeight = 160;
  static const double chartAxisWidth = 40;
  static const double chartAxisGap = 12;
  static const double chartBarGap = 6;
  static const double chartBarRadius = 4;
  static const double chartAxisLabelSize = 11;
  static const double chartAxisLabelHeight = 20;
  static const double chartAxisLabelLineHeight = 12;
  static const EdgeInsets chartTooltipPadding = EdgeInsets.symmetric(vertical: 6, horizontal: 12);

  /// "Čeka na obradu" (v3 §5): kartica 320, redovi s paddingom 12, ikona 17 i broj 15.
  static const double pendingQueueWidth = 320;
  static const double pendingQueueTitleGap = 12;
  static const double pendingQueueRowPadding = 12;
  static const double pendingQueueCountSize = 15;

  /// Tabela "Posljednje transakcije" (2a): red 44 plus donja ivica, prva i zadnja ćelija 24 od ivice kartice.
  static const double recentTableRowHeight = 44 + borderWidthThin;
  static const double recentTableEdgePadding = 24;

  /// Korisnik u tabeli (2d): avatar 32 i 10 do imena. Pločica kartice u panelu 44×30 sa zaobljenjem 8 i tačka
  /// statusa 5 od riječi, a tab panela ima padding 12/4 i 20 do sljedećeg (16 + razmak 4).
  static const double userAvatarGap = 10;

  /// Slika uz ime u tabeli i u redu podataka panela, sa svojim razmakom i veličinom inicijala.
  static const double personAvatarSize = 20;
  static const double personAvatarGap = 6;
  static const double personInitialsSize = 9;

  /// Izabrana slika u dijalogu "Moja slika" na desktopu.
  static const double photoPreviewSize = 96;
  static const double photoPreviewInitialsSize = 32;

  /// U užoj koloni ime ima prednost i slika se ne crta.
  static const double personAvatarMinWidth = 130;
  static const double cardThumbWidth = 44;
  static const double cardThumbHeight = 30;
  static const EdgeInsets detailsTabPadding = EdgeInsets.symmetric(vertical: 12, horizontal: 4);
  static const double detailsTabGap = 20;
  static const double cardStatusDotGap = 5;
  static const double detailsTabIndicator = 2;
}
