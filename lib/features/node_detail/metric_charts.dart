import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../app/theme/sao_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ping_processor.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';

class ChartSeriesData {
  const ChartSeriesData({
    required this.label,
    required this.color,
    required this.points,
    this.fill = true,
  });

  final String label;
  final Color color;
  final List<({DateTime time, double value})> points;
  final bool fill;
}

/// Interactive SAO-styled time-series chart card backed by `fl_chart`.
class LoadChartCard extends StatelessWidget {
  const LoadChartCard({
    super.key,
    required this.title,
    required this.currentValue,
    required this.series,
    required this.formatY,
    this.formatTooltip,
    this.minY = 0,
    this.fixedMaxY,
    this.subtitle,
    this.isMultiDay = false,
  });

  final String title;
  final String currentValue;
  final String? subtitle;
  final List<ChartSeriesData> series;
  final String Function(double value) formatY;
  final String Function(double value)? formatTooltip;
  final double minY;
  final double? fixedMaxY;
  final bool isMultiDay;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final allPoints = series.expand((s) => s.points).toList();
    if (allPoints.isEmpty) {
      return SaoCard(
        padding: const EdgeInsets.all(14),
        radius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(p),
            const SizedBox(height: 20),
            Center(
              child: Text(
                '当前时间范围暂无采样数据',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      );
    }

    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double dataMaxY = minY;
    for (final pt in allPoints) {
      final x = pt.time.millisecondsSinceEpoch.toDouble();
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (pt.value > dataMaxY) dataMaxY = pt.value;
    }
    if (maxX <= minX) maxX = minX + 60000;
    final maxY = fixedMaxY ?? (dataMaxY <= minY ? minY + 1 : dataMaxY * 1.18);
    final yInterval = math.max((maxY - minY) / 3.0, 0.0001);
    final timeFmt = isMultiDay ? DateFormat('MM/dd HH:mm') : DateFormat('HH:mm');
    final xInterval = (maxX - minX) / 3.0;

    return SaoCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(p),
          if (series.length > 1) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              children: [
                for (final s in series)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: s.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.label,
                        style: TextStyle(fontSize: 11, color: p.textSecondary),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: LineChart(
              LineChartData(
                minX: minX,
                maxX: maxX,
                minY: minY,
                maxY: maxY,
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: p.borderSubtle,
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: yInterval,
                      getTitlesWidget: (v, meta) {
                        if (v > maxY * 0.99 && fixedMaxY == null) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              formatY(v),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: p.textMuted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: xInterval,
                      getTitlesWidget: (v, meta) {
                        if ((v - minX).abs() < (maxX - minX) * 0.04) {
                          return const SizedBox.shrink();
                        }
                        final maxDistance = maxX - v;
                        if (maxDistance > 1 && maxDistance < xInterval * 0.6) {
                          return const SizedBox.shrink();
                        }
                        final dt = DateTime.fromMillisecondsSinceEpoch(v.round()).toLocal();
                        return SideTitleWidget(
                          meta: meta,
                          fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              timeFmt.format(dt),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: p.textMuted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => p.card.withValues(alpha: 0.96),
                    tooltipBorder: BorderSide(color: p.border),
                    tooltipBorderRadius: BorderRadius.circular(10),
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) {
                      return spots.asMap().entries.map((entry) {
                        final spot = entry.value;
                        final s = series[spot.barIndex];
                        final dt = DateTime.fromMillisecondsSinceEpoch(
                          spot.x.round(),
                        ).toLocal();
                        final prefix = entry.key == 0
                            ? '${DateFormat('MM-dd HH:mm:ss').format(dt)}\n'
                            : '';
                        return LineTooltipItem(
                          '$prefix${s.label}: ${(formatTooltip ?? formatY)(spot.y)}',
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: s.color,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  for (final s in series)
                    LineChartBarData(
                      isCurved: true,
                      curveSmoothness: 0.18,
                      preventCurveOverShooting: true,
                      color: s.color,
                      barWidth: 1.9,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: s.fill,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            s.color.withValues(alpha: 0.22),
                            s.color.withValues(alpha: 0.01),
                          ],
                        ),
                      ),
                      spots: [
                        for (final pt in s.points)
                          FlSpot(
                            pt.time.millisecondsSinceEpoch.toDouble(),
                            pt.value,
                          ),
                      ],
                    ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(SaoPalette p) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(fontSize: 11, color: p.textMuted),
                ),
            ],
          ),
        ),
        Text(
          currentValue,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: p.brand,
          ),
        ),
      ],
    );
  }
}

/// Multi-carrier Ping latency & packet-loss chart supporting SAO's
/// `削峰平滑` (MAD spike clamping) and `断点连线` (gap bridging).
class PingMultiLineChart extends StatelessWidget {
  const PingMultiLineChart({
    super.key,
    required this.tasks,
    required this.records,
    required this.hiddenTaskIds,
    required this.smoothSpikes,
    required this.connectGaps,
    required this.isMultiDay,
  });

  final List<PingTaskSummary> tasks;
  final List<PingRecord> records;
  final Set<int> hiddenTaskIds;
  final bool smoothSpikes;
  final bool connectGaps;
  final bool isMultiDay;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final visibleTasks = tasks
        .asMap()
        .entries
        .where((e) => !hiddenTaskIds.contains(e.value.id))
        .toList();

    if (visibleTasks.isEmpty) {
      return SizedBox(
        height: 190,
        child: Center(
          child: Text(
            '已隐藏全部线路，点击上方胶囊可重新显示',
            style: TextStyle(fontSize: 12.5, color: p.textMuted),
          ),
        ),
      );
    }

    final grouped = <int, List<PingRecord>>{};
    for (final r in records) {
      grouped.putIfAbsent(r.taskId, () => []).add(r);
    }

    final processedByBar = <({
      PingTaskSummary task,
      Color color,
      List<ProcessedPingPoint> points,
      Map<int, ProcessedPingPoint> byEpoch,
    })>[];

    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = 10;

    for (final entry in visibleTasks) {
      final raw = grouped[entry.value.id] ?? const <PingRecord>[];
      final processed = PingSeriesProcessor.process(
        raw,
        smoothSpikes: smoothSpikes,
        connectGaps: connectGaps,
      );
      final byEpoch = <int, ProcessedPingPoint>{};
      for (final pt in processed) {
        final ms = pt.time.millisecondsSinceEpoch;
        byEpoch[ms] = pt;
        final x = ms.toDouble();
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (pt.displayMs != null && pt.displayMs! > maxY) {
          maxY = pt.displayMs!;
        }
      }
      processedByBar.add((
        task: entry.value,
        color: p.pingColorFor(entry.value.name, entry.key),
        points: processed,
        byEpoch: byEpoch,
      ));
    }

    if (minX.isInfinite || maxX.isInfinite) {
      return SizedBox(
        height: 190,
        child: Center(
          child: Text(
            '该时间段暂无 Ping 探测数据',
            style: TextStyle(fontSize: 12.5, color: p.textMuted),
          ),
        ),
      );
    }

    if (maxX <= minX) maxX = minX + 60000;
    final topY = (maxY * 1.16).clamp(10.0, 99999.0);
    final yInterval = math.max(topY / 4.0, 1.0);
    final timeFmt = isMultiDay ? DateFormat('MM/dd HH:mm') : DateFormat('HH:mm');
    final xInterval = (maxX - minX) / 3.0;

    return SizedBox(
      height: 230,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: 0,
          maxY: topY,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: p.borderSubtle,
              strokeWidth: 1,
              dashArray: const [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: yInterval,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      '${v.round()} ms',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 9.5, color: p.textMuted),
                    ),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: xInterval,
                getTitlesWidget: (v, meta) {
                  if ((v - minX).abs() < (maxX - minX) * 0.04) {
                    return const SizedBox.shrink();
                  }
                  final maxDistance = maxX - v;
                  if (maxDistance > 1 && maxDistance < xInterval * 0.6) {
                    return const SizedBox.shrink();
                  }
                  final dt = DateTime.fromMillisecondsSinceEpoch(v.round()).toLocal();
                  return SideTitleWidget(
                    meta: meta,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        timeFmt.format(dt),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: TextStyle(fontSize: 9.5, color: p.textMuted),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => p.card.withValues(alpha: 0.96),
              tooltipBorder: BorderSide(color: p.border),
              tooltipBorderRadius: BorderRadius.circular(10),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) {
                return spots.asMap().entries.map((entry) {
                  final spot = entry.value;
                  final bar = processedByBar[spot.barIndex];
                  final epoch = spot.x.round();
                  final meta = bar.byEpoch[epoch];
                  final dt = DateTime.fromMillisecondsSinceEpoch(epoch).toLocal();
                  final prefix = entry.key == 0
                      ? '${DateFormat('MM-dd HH:mm:ss').format(dt)}\n'
                      : '';
                  final rawSuffix = (meta != null && meta.isClamped && meta.rawMs != null)
                      ? ' (原 ${meta.rawMs!.toStringAsFixed(0)}ms)'
                      : '';
                  return LineTooltipItem(
                    '$prefix${bar.task.name}: ${KomariFormatters.formatLatency(spot.y)}$rawSuffix',
                    TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: bar.color,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          lineBarsData: [
            for (final bar in processedByBar)
              LineChartBarData(
                isCurved: smoothSpikes,
                curveSmoothness: 0.2,
                preventCurveOverShooting: true,
                color: bar.color,
                barWidth: 1.85,
                dotData: const FlDotData(show: false),
                spots: [
                  for (final pt in bar.points)
                    pt.displayMs == null
                        ? FlSpot.nullSpot
                        : FlSpot(
                            pt.time.millisecondsSinceEpoch.toDouble(),
                            pt.displayMs!,
                          ),
                ],
              ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }
}
