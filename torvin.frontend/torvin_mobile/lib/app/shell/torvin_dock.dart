import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:torvin_core/torvin_core.dart';

/// Tab docka, istim redom kao grane u routeru.
typedef _Tab = ({String label, IconData icon});

/// Donja navigacija koja pluta iznad dna. Podloga aktivnog taba klizi do novog.
/// Stoji u `bottomNavigationBar` okvira s `extendBody`, pa tijelo dobija donji razmak koliki je dock.
class TorvinDock extends StatelessWidget {
  const TorvinDock({super.key, required this.currentIndex, required this.onTap, required this.notificationsCount});

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Broj nepročitanih na tabu Obavijesti. Nula se ne prikazuje.
  final int notificationsCount;

  static const List<_Tab> _tabs = [
    (label: 'Početna', icon: LucideIcons.house),
    (label: 'Kartice', icon: LucideIcons.creditCard),
    (label: 'Transakcije', icon: LucideIcons.arrowLeftRight),
    (label: 'Obavijesti', icon: LucideIcons.bell),
  ];

  static const int _notificationsTab = 3;

  void _select(int index) {
    if (index != currentIndex) {
      HapticFeedback.selectionClick();
    }
    onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final dark = theme.brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppConstants.dockSlideDuration;
    final bottom = MediaQuery.viewPaddingOf(context).bottom + AppConstants.dockBottomGap;

    return Padding(
      padding: EdgeInsets.fromLTRB(AppConstants.dockMargin, 0, AppConstants.dockMargin, bottom),
      child: Container(
        height: AppConstants.dockHeight,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppConstants.dockRadius),
          boxShadow: [
            BoxShadow(
              color: colors.dockShadow,
              offset: Offset(0, dark ? AppConstants.dockShadowOffsetDark : AppConstants.dockShadowOffsetLight),
              blurRadius: dark ? AppConstants.dockShadowBlurDark : AppConstants.dockShadowBlurLight,
            ),
          ],
        ),
        // Ivica je iznad sadržaja, da ne umanji unutrašnji prostor trake
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.dockBorder),
          borderRadius: BorderRadius.circular(AppConstants.dockRadius),
        ),
        padding: const EdgeInsets.all(AppConstants.dockPadding),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - (_tabs.length - 1) * AppConstants.dockTabGap) / _tabs.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  key: const ValueKey('dock-indicator'),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  left: currentIndex * (width + AppConstants.dockTabGap),
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dockActive,
                      borderRadius: BorderRadius.circular(AppConstants.dockTabRadius),
                      border: Border(top: BorderSide(color: colors.dockHighlight)),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppConstants.dockTabGap,
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      Expanded(
                        child: _DockTab(
                          tab: _tabs[i],
                          position: i + 1,
                          count: _tabs.length,
                          selected: i == currentIndex,
                          badge: i == _notificationsTab ? notificationsCount : 0,
                          duration: duration,
                          onTap: () => _select(i),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Gradijent iza docka, da se sadržaj lijepo gubi. Stoji u tijelu okvira, a ne uz dock, da snackbar ostane iznad njega.
class DockFade extends StatelessWidget {
  const DockFade({super.key});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    // U tijelu s `extendBody` je donji razmak visina docka, a uz otvorenu tastaturu je nula: tada docka nema, pa ni
    // gradijenta, da ne blijedi polje u koje se kuca
    final dockHeight = MediaQuery.paddingOf(context).bottom;
    if (dockHeight == 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: SizedBox(
        height: dockHeight + AppConstants.dockFadeHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [surface.withAlpha(0), surface],
              stops: const [0, AppConstants.dockFadeStop],
            ),
          ),
        ),
      ),
    );
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.tab,
    required this.position,
    required this.count,
    required this.selected,
    required this.badge,
    required this.duration,
    required this.onTap,
  });

  final _Tab tab;
  final int position;
  final int count;
  final bool selected;
  final int badge;
  final Duration duration;
  final VoidCallback onTap;

  /// "1 nova", "2 nove", "5 novih", "11 novih", "21 nova".
  static String _newCount(int count) {
    final ones = count % 10;
    final teen = count % 100 >= 11 && count % 100 <= 14;
    if (ones == 1 && !teen) {
      return '$count nova';
    }
    return ones >= 2 && ones <= 4 && !teen ? '$count nove' : '$count novih';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final iconColor = selected ? context.torvinColors.dockActiveIcon : scheme.onSurfaceVariant;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: selected,
      label: badge > 0 ? '${tab.label}, ${_newCount(badge)}' : '${tab.label}, tab $position od $count',
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.dockTabRadius),
          // Podloga aktivnog taba je ispod, pa tab nema svoju boju pod mišem
          hoverColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  TweenAnimationBuilder<Color?>(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    tween: ColorTween(end: iconColor),
                    builder: (_, color, _) => Icon(tab.icon, size: AppConstants.dockIconSize, color: color),
                  ),
                  if (badge > 0)
                    Positioned(
                      top: AppConstants.tabBadgeTop,
                      right: AppConstants.tabBadgeRight,
                      child: _Badge(count: badge),
                    ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingXS),
              // Duga labela ili veliki sistemski font se smanje da stanu u tab, umjesto da se prelome
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedDefaultTextStyle(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    style: theme.textTheme.labelSmall!.copyWith(
                      fontSize: AppConstants.dockLabelSize,
                      height: AppConstants.dockLabelLineHeight / AppConstants.dockLabelSize,
                      letterSpacing: 0,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                    child: Text(tab.label, maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Broj nepročitanih s prstenom u boji trake; duži broj ga razvuče u pilulu.
class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      height: AppConstants.tabBadgeSize,
      constraints: const BoxConstraints(minWidth: AppConstants.tabBadgeSize),
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.tabBadgePadding),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(AppConstants.tabBadgeSize / 2),
      ),
      // Prsten je izvan kruga, pa ne smanjuje njegovih 18
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppConstants.tabBadgeSize / 2),
        border: Border.all(
          color: scheme.surfaceContainerLowest,
          width: AppConstants.tabBadgeBorder,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          count > AppConstants.tabBadgeMax ? '${AppConstants.tabBadgeMax}+' : '$count',
          textScaler: TextScaler.noScaling,
          style: theme.textTheme.labelSmall!.copyWith(
            color: context.torvinColors.dockBadgeText,
            height: AppConstants.tabBadgeSize / AppConstants.dockLabelSize,
            fontSize: AppConstants.dockLabelSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}
