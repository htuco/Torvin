import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../data/admin_dashboard_response.dart';
import 'dashboard_format.dart';

/// Grafikon volumena (2a): stupac po lokalnom danu perioda, veliki dani (bar pola najvećeg) u primarnoj, a onaj pod mišem taman s
/// tooltipom (datum, iznos i broj transakcija). Iznad je zbir prometa i broj transakcija za period.
class VolumeChart extends StatefulWidget {
  const VolumeChart({super.key, required this.range, required this.data});

  final AdminDashboardRange range;
  final AdminDashboardResponse data;

  @override
  State<VolumeChart> createState() => _VolumeChartState();
}

class _VolumeChartState extends State<VolumeChart> {
  /// Stupac pod mišem; `null` kad miš nije nad grafikonom.
  int? _hovered;

  /// Najviše toliko datuma ispod X ose, da se ne preklapaju (2a ima 6 za 30 dana).
  static const int _maxDayLabels = 6;

  static String _transactions(int count) {
    final lastTwo = count % 100;
    final last = count % 10;
    final few = last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14);
    return last == 1 && lastTwo != 11 ? 'transakcija' : (few ? 'transakcije' : 'transakcija');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final data = widget.data;
    final volume = data.volume;
    final currency = data.turnoverCurrencyCode;
    final count = volume.fold(0, (sum, day) => sum + day.count);
    final maxAmount = volume.fold(0.0, (max, day) => day.amount > max ? day.amount : max);
    final step = DashboardFormat.axisStep(maxAmount);
    final labelEvery = volume.length <= 1 ? 1 : ((volume.length - 1) / (_maxDayLabels - 1)).ceil();
    // Datumi od prvog dana s istim korakom i uvijek današnji (2a: 06.04. … 05.05.). Datum preblizu današnjem se
    // izostavlja, da se oznake ne preklope
    bool labeled(int index) =>
        index == volume.length - 1 || (index % labelEvery == 0 && volume.length - 1 - index >= labelEvery / 2);
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      fontSize: AppConstants.chartAxisLabelSize,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      height: AppConstants.chartAxisLabelLineHeight / AppConstants.chartAxisLabelSize,
      color: scheme.onSurfaceVariant,
    );
    final secondary = theme.textTheme.bodySmall?.copyWith(color: colors.subdued);

    return PanelCard(
      child: Padding(
        padding: AppConstants.chartCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text('Volumen transakcija', style: theme.textTheme.titleSmall),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: MoneyFormatter.format(data.turnover, currency: currency),
                        style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: ' · ${CountFormatter.format(count)} ${_transactions(count)}'),
                    ],
                  ),
                  style: secondary,
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingMD),
            SizedBox(
              height: AppConstants.chartHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final plotWidth = constraints.maxWidth - AppConstants.chartAxisWidth - AppConstants.chartAxisGap;
                  final barWidth = volume.isEmpty
                      ? 0.0
                      : (plotWidth - AppConstants.chartBarGap * (volume.length - 1)) / volume.length;

                  return BarChart(
                    BarChartData(
                      minY: 0,
                      maxY: step * 3,
                      alignment: BarChartAlignment.spaceBetween,
                      barGroups: [
                        for (final (index, day) in volume.indexed)
                          BarChartGroupData(
                            x: index,
                            barRods: [
                              BarChartRodData(
                                toY: day.amount,
                                width: barWidth,
                                color: switch (index) {
                                  _ when index == _hovered => scheme.inverseSurface,
                                  // Veliki dani su u primarnoj, a mali prigušeni (v3 §5)
                                  _ when day.amount * 2 >= maxAmount && maxAmount > 0 => scheme.primary,
                                  _ => colors.chartBar,
                                },
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(AppConstants.chartBarRadius),
                                ),
                              ),
                            ],
                          ),
                      ],
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        horizontalInterval: step,
                        getDrawingHorizontalLine: (_) =>
                            FlLine(color: scheme.surfaceContainerHigh, strokeWidth: AppConstants.borderWidthThin),
                      ),
                      borderData: FlBorderData(
                        show: true,
                        border: Border(bottom: BorderSide(color: scheme.outline)),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: step,
                            reservedSize: AppConstants.chartAxisWidth + AppConstants.chartAxisGap,
                            getTitlesWidget: (value, meta) => Padding(
                              padding: const EdgeInsets.only(right: AppConstants.chartAxisGap),
                              child: Text(DashboardFormat.axis(value), style: axisStyle, textAlign: TextAlign.end),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: AppConstants.chartAxisLabelHeight,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (!labeled(index)) {
                                return const SizedBox.shrink();
                              }
                              // Prvi i zadnji datum ostaju unutar grafikona, poravnati s ivicama kao u 2a
                              return SideTitleWidget(
                                meta: meta,
                                fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                                child: Text(DashboardFormat.shortDay(volume[index].date), style: axisStyle),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchCallback: (event, response) {
                          final index = event.isInterestedForInteractions ? response?.spot?.touchedBarGroupIndex : null;
                          if (index != _hovered) {
                            setState(() => _hovered = index);
                          }
                        },
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => scheme.inverseSurface,
                          tooltipBorderRadius: BorderRadius.circular(AppConstants.radiusIcon),
                          tooltipPadding: AppConstants.chartTooltipPadding,
                          maxContentWidth: double.infinity,
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final day = volume[groupIndex];
                            final style = theme.textTheme.labelMedium!.copyWith(
                              fontWeight: FontWeight.w400,
                              color: scheme.onInverseSurface,
                            );
                            return BarTooltipItem(
                              DashboardFormat.day(day.date),
                              style.copyWith(fontWeight: FontWeight.w600),
                              children: [
                                TextSpan(
                                  text:
                                      ' · ${MoneyFormatter.format(day.amount, currency: currency)}'
                                      ' · ${CountFormatter.format(day.count)} tr.',
                                  style: style,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
