import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

import 'auth_hero.dart';
import 'auth_theme.dart';

/// Okvir auth ekrana: hero, a preko njegovog dna bijeli dio s naslovom i sadržajem. Sadržaj dobija preostalu visinu,
/// pa dugmad stoje na dnu, a na niskom ekranu ili uz tastaturu cijeli ekran se skrola.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.hero,
    required this.title,
    required this.subtitle,
    this.subtitleSpans = const [],
    this.largeTitle = false,
    this.header,
    this.scrollController,
    required this.child,
  });

  final AuthHero hero;
  final String title;
  final String subtitle;

  /// Nastavak podnaslova s drugim stilom (npr. podebljan email).
  final List<InlineSpan> subtitleSpans;

  /// Iznad naslova (traka koraka registracije).
  final Widget? header;

  /// Zadaje ga ekran koji na istom okviru mijenja sadržaj, da se vrati na vrh.
  final ScrollController? scrollController;

  /// Naslov prijave je veći od ostalih.
  final bool largeTitle;

  /// Stupac koji puni preostalu visinu (`Spacer` ispred dugmadi).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: authTheme(),
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final top = MediaQuery.paddingOf(context).top;
          final (size, lineHeight) = largeTitle
              ? (AuthStyle.loginTitleSize, AuthStyle.loginTitleLineHeight)
              : (AuthStyle.titleSize, AuthStyle.titleLineHeight);

          // Auth je svijetao i na tamnom uređaju; kad se hero odskrola, ikone statusne trake moraju biti tamne
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              body: CustomScrollView(
                controller: scrollController,
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Stack(
                      children: [
                        Positioned(left: 0, right: 0, top: 0, child: hero),
                        Column(
                          children: [
                            SizedBox(height: hero.height + top - AuthStyle.sheetOverlap),
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLowest,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(AuthStyle.sheetRadius),
                                  ),
                                ),
                                padding: const EdgeInsets.all(AppConstants.spacingLG),
                                child: SafeArea(
                                  top: false,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      ?header,
                                      Text(
                                        title,
                                        style: theme.textTheme.headlineSmall?.copyWith(
                                          fontSize: size,
                                          height: lineHeight / size,
                                        ),
                                      ),
                                      const SizedBox(height: AppConstants.spacingXS),
                                      Text.rich(
                                        TextSpan(text: subtitle, children: subtitleSpans),
                                        style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                                      ),
                                      Expanded(child: child),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
