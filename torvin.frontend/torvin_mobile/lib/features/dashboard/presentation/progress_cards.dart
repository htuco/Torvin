import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../budget/data/budget_response.dart';
import '../../budget/presentation/budget_text.dart';
import '../../savings/data/savings_goal_response.dart';

/// Kartice napretka na Početnoj (1b), u dvije kolone ispod karusela: "Štednja" s najbližim ciljem i "Budžet" s
/// budžetom tekućeg mjeseca. Dodir otvara modul (1b: "Štednja i Budžet se otvaraju s kartica napretka").
class ProgressCards extends StatelessWidget {
  const ProgressCards({super.key, required this.topSavingsGoal, required this.monthBudget});

  final SavingsGoalResponse? topSavingsGoal;
  final DashboardBudgetResponse? monthBudget;

  @override
  Widget build(BuildContext context) {
    // Kartice su iste visine i kad se tekst prelomi, kao ćelije mreže u 1b
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _SavingsCard(goal: topSavingsGoal)),
          const SizedBox(width: AppConstants.spacingRow),
          Expanded(child: _BudgetCard(budget: monthBudget)),
        ],
      ),
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.goal});

  final SavingsGoalResponse? goal;

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    final theme = Theme.of(context);
    return _ProgressCard(
      icon: LucideIcons.piggyBank,
      title: 'Štednja',
      percent: goal?.percent,
      color: context.torvinColors.successDot,
      onTap: () => context.push(AppRoutes.savings),
      children: goal == null
          ? [Text('Nema aktivnog cilja', style: _ProgressCard.stateStyle(theme)), const _Link('Postavi cilj')]
          : [
              Text(goal.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ProgressCard.stateStyle(theme)),
              MoneyText(goal.currentAmount, currency: goal.currencyCode, style: theme.textTheme.titleSmall),
            ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget});

  final DashboardBudgetResponse? budget;

  @override
  Widget build(BuildContext context) {
    final budget = this.budget;
    final theme = Theme.of(context);
    return _ProgressCard(
      icon: LucideIcons.chartPie,
      title: 'Budžet',
      percent: budget?.percent,
      color: budget?.state.barColor(context),
      onTap: () => context.push(AppRoutes.budget),
      children: budget == null
          ? [
              Text(
                '${DateFormatter.monthName(DateTime.now().month)} nije postavljen',
                style: _ProgressCard.stateStyle(theme),
              ),
              const _Link('Postavi budžet'),
            ]
          : [
              MoneyText(budget.spentAmount, currency: budget.currencyCode, style: theme.textTheme.titleSmall),
              StatusLabel(
                label: budget.state.label,
                tone: budget.state.tone,
                dotSize: AppConstants.statusDotSize,
                gap: AppConstants.chipGap,
              ),
            ],
    );
  }
}

/// "+ Postavi cilj": poziv kad podatka još nema. Dodirom radi cijela kartica.
class _Link extends StatelessWidget {
  const _Link(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onPrimaryContainer;
    return Row(
      spacing: AppConstants.spacingXS,
      children: [
        Icon(LucideIcons.plus, size: AppConstants.filterIconSize, color: color),
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

/// Kartica v3 §3: ikon-pločica lijevo, prsten desno (isprekidan dok ništa nije postavljeno), naziv 15/600 i stanje.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.icon,
    required this.title,
    required this.percent,
    required this.color,
    required this.onTap,
    required this.children,
  });

  final IconData icon;
  final String title;
  final int? percent;
  final Color? color;
  final VoidCallback onTap;
  final List<Widget> children;

  static TextStyle? stateStyle(ThemeData theme) =>
      theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(AppConstants.radiusCard));
    final percent = this.percent;

    return DecoratedBox(
      decoration: const BoxDecoration(borderRadius: radius, boxShadow: [AppConstants.cardShadow]),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: scheme.outline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingMD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppConstants.progressCardGap,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: AppConstants.listIconBox,
                      height: AppConstants.listIconBox,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                      ),
                      child: Icon(icon, size: AppConstants.listIconSize, color: scheme.primary),
                    ),
                    percent == null
                        ? CustomPaint(
                            size: const Size.square(AppConstants.listIconBox),
                            painter: _DashedRing(scheme.outline),
                          )
                        : _Ring(percent: percent, color: color ?? scheme.primary),
                  ],
                ),
                // Naziv i stanje su jedan blok, a link ili iznos ispod
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: AppConstants.listRowLineHeight / 15,
                      ),
                    ),
                    children.first,
                  ],
                ),
                ...children.skip(1),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prsten napretka s procentom u sredini.
class _Ring extends StatelessWidget {
  const _Ring({required this.percent, required this.color});

  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.square(
      dimension: AppConstants.listIconBox,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: (percent / 100).clamp(0, 1),
            strokeWidth: AppConstants.ringWidth,
            color: color,
            backgroundColor: theme.colorScheme.surfaceContainerHigh,
            strokeAlign: CircularProgressIndicator.strokeAlignInside,
          ),
          Center(
            child: Text(
              '$percent%',
              textScaler: TextScaler.noScaling,
              style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppConstants.ringWidth;
    // Vanjski promjer 36, crtica i razmak 4 po luku
    final rect = (Offset.zero & size).deflate(AppConstants.ringWidth);
    final dash = AppConstants.ringDash / (rect.width / 2);
    for (var start = 0.0; start < 2 * math.pi - dash; start += 2 * dash) {
      canvas.drawArc(rect, start, dash, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing oldDelegate) => oldDelegate.color != color;
}
