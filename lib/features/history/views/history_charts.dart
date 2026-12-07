import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';

/// A card with a title around a chart.
class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            SizedBox(height: spacing.md),
            SizedBox(height: 180, child: child),
          ],
        ),
      ),
    );
  }
}

FlTitlesData _titles({
  required BuildContext context,
  required Widget Function(double value, TitleMeta meta) bottom,
}) {
  final style = Theme.of(context).textTheme.labelSmall;
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 36,
        interval: 25,
        getTitlesWidget: (value, meta) =>
            SideTitleWidget(meta: meta, child: Text('${value.toInt()}%', style: style)),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: bottom),
    ),
  );
}

FlGridData _grid(ColorScheme scheme) => FlGridData(
      drawVerticalLine: false,
      horizontalInterval: 25,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: scheme.outlineVariant, strokeWidth: 1, dashArray: [4, 4]),
    );

/// Bar chart: accuracy (%) per category.
class CategoryAccuracyChart extends StatelessWidget {
  const CategoryAccuracyChart({super.key, required this.categories});

  final List<CategoryAccuracy> categories;

  static String _short(String name) => name.length <= 10 ? name : '${name.substring(0, 9)}…';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = categories.take(6).toList();
    return Semantics(
      label: 'Accuracy by category: ${[
        for (final c in shown) '${c.categoryName} ${(c.accuracy * 100).round()} percent',
      ].join(', ')}',
      excludeSemantics: true,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: 100,
          gridData: _grid(scheme),
          borderData: FlBorderData(show: false),
          titlesData: _titles(
            context: context,
            bottom: (value, meta) {
              final i = value.toInt();
              if (i < 0 || i >= shown.length) return const SizedBox.shrink();
              return SideTitleWidget(
                meta: meta,
                child: Text(
                  _short(shown[i].categoryName),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              );
            },
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${shown[group.x].categoryName}\n'
                '${shown[group.x].correct}/${shown[group.x].total} correct',
                Theme.of(context).textTheme.labelMedium!.copyWith(color: scheme.onInverseSurface),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < shown.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: shown[i].accuracy * 100,
                    color: scheme.primary,
                    width: 18,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: 100,
                      color: scheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Line chart: accuracy (%) of the last matches, oldest on the left.
class AccuracyTrendChart extends StatelessWidget {
  const AccuracyTrendChart({super.key, required this.matches});

  /// Oldest first.
  final List<MatchSummary> matches;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Accuracy over the last ${matches.length} matches: ${[
        for (final m in matches) '${(m.accuracy * 100).round()} percent',
      ].join(', ')}',
      excludeSemantics: true,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          minX: 0,
          maxX: (matches.length - 1).clamp(1, 100).toDouble(),
          gridData: _grid(scheme),
          borderData: FlBorderData(show: false),
          titlesData: _titles(
            context: context,
            bottom: (value, meta) => value == value.roundToDouble()
                ? SideTitleWidget(
                    meta: meta,
                    child: Text(
                      '${value.toInt() + 1}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${s.y.round()}%',
                    Theme.of(context).textTheme.labelMedium!.copyWith(color: scheme.onInverseSurface),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < matches.length; i++)
                  FlSpot(i.toDouble(), matches[i].accuracy * 100),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: scheme.tertiary,
              barWidth: 3,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: scheme.tertiary,
                  strokeColor: scheme.surface,
                  strokeWidth: 2,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: scheme.tertiary.withValues(alpha: 0.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
