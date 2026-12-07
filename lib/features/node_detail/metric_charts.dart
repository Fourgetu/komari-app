import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;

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

/// "Nice" axis scale: round tick steps (1 / 2 / 2.5 / 5 × 10ⁿ) so labels read
/// as `0 · 200 MB · 400 MB` instead of `151.4 MB · 302.7 MB`.
///
/// With [binary] the step is picked inside the matching 1024-based unit so
/// byte values land on round KB / MB / GB labels.
({double max, double interval}) niceChartAxis(
  double dataMax, {
  double? fixedMax,
  bool binary = false,
  int targetTicks = 4,
}) {
  final top = fixedMax ?? (dataMax <= 0 ? 1.0 : dataMax * 1.12);
  final raw = top / targetTicks;
  if (raw <= 0 || raw.isNaN || raw.isInfinite) {
    return (max: top <= 0 ? 1.0 : top, interval: top <= 0 ? 1.0 : top);
  }
  // Pick the 1024-based unit from the axis top (not the step) so a 1.9 GB
  // axis ticks in GB (0.5 / 1 / 1.5 GB) instead of mixing `1000 MB` + `1.5 GB`.
  var unit = 1.0;
  if (binary) {
    while (top / unit >= 1024) {
      unit *= 1024;
    }
  }
  final scaled = raw / unit;
  final mag = math.pow(10, (math.log(scaled) / math.ln10).floor()).toDouble();
  final norm = scaled / mag;
  final nice = norm <= 1
      ? 1.0
      : norm <= 2
          ? 2.0
          : norm <= 2.5
              ? 2.5
              : norm <= 5
                  ? 5.0
                  : 10.0;
  final step = nice * mag * unit;
  final max = fixedMax ?? step * (top / step - 1e-9).ceil();
  return (max: max, interval: step);
}

/// Whether a Y label at [v] should be hidden: fl_chart always draws a label at
/// the axis max even when it is not on the tick grid, which then crowds the
/// tick right below it.
bool _isCrowdedAxisMax(double v, double min, double max, double interval) {
  if ((v - max).abs() > interval * 1e-6) return false;
  final remainder = (max - min) % interval;
  if (remainder < interval * 1e-6 || interval - remainder < interval * 1e-6) {
    return false;
  }
  return remainder < interval * 0.6;
}

/// Drops a redundant trailing `.0` (e.g. `200.0 MB` → `200 MB`) on axis ticks.
String _trimAxisLabel(String s) =>
    s.replaceFirstMapped(RegExp(r'(\d+)\.0+(?=\D|$)'), (m) => m[1]!);

/// Width needed for the widest Y-axis label so labels never wrap.
double _axisReservedWidth(Iterable<String> labels, TextStyle style) {
  var widest = 0.0;
  for (final l in labels) {
    final tp = TextPainter(
      text: TextSpan(text: l, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (tp.width > widest) widest = tp.width;
  }
  return (widest + 10).clamp(28.0, 72.0);
}

/// Time-axis labels are only drawn for interior ticks: the first/last positions
/// sit on the chart edge where fl_chart centres (and clips / overlaps) them.
bool _isEdgeTimeTick(double v, double minX, double maxX) {
  final span = maxX - minX;
  return (v - minX).abs() < span * 0.04 || (maxX - v).abs() < span * 0.12;
}

/// Interactive SAO-styled time-series chart card backed by `fl_chart`.
class LoadChartCard extends StatelessWidget {
  const LoadChartCard({
    super.key,
    required this.title,
    required this.currentValue,
    required this.series,
    required this.formatY,
    this.minY = 0,
    this.fixedMaxY,
    this.subtitle,
    this.isMultiDay = false,
    this.binaryUnits = false,
  });

  final String title;
  final String currentValue;
  final String? subtitle;
  final List<ChartSeriesData> series;
  final String Function(double value) formatY;
  final double minY;
  final double? fixedMaxY;
  final bool isMultiDay;

  /// Values are bytes (or bytes/s): pick 1024-based round ticks.
  final bool binaryUnits;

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
    final axis = fixedMaxY == 100
        ? (max: 100.0, interval: 25.0)
        : niceChartAxis(
            dataMaxY - minY,
            fixedMax: fixedMaxY == null ? null : fixedMaxY! - minY,
            binary: binaryUnits,
          );
    final maxY = minY + axis.max;
    final yInterval = math.max(axis.interval, 0.0001);
    final axisStyle = TextStyle(fontSize: 10, color: p.textMuted, height: 1.1);
    String yLabel(double v) => _trimAxisLabel(formatY(v));
    final yReserved = _axisReservedWidth(
      [
        for (var v = minY; v <= maxY + yInterval * 1e-6; v += yInterval) yLabel(v),
        yLabel(maxY),
      ],
      axisStyle,
    );
    final timeFmt = isMultiDay ? DateFormat('MM/dd HH:mm') : DateFormat('HH:mm');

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
                      reservedSize: yReserved,
                      interval: yInterval,
                      getTitlesWidget: (v, meta) {
                        if (_isCrowdedAxisMax(v, minY, maxY, yInterval)) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            yLabel(v),
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.right,
                            style: axisStyle,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: (maxX - minX) / 3.0,
                      getTitlesWidget: (v, meta) {
                        if (_isEdgeTimeTick(v, minX, maxX)) {
                          return const SizedBox.shrink();
                        }
                        final dt = DateTime.fromMillisecondsSinceEpoch(v.round()).toLocal();
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            timeFmt.format(dt),
                            maxLines: 1,
                            softWrap: false,
                            style: axisStyle,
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
                          '$prefix${s.label}: ${formatY(spot.y)}',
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
    final axis = niceChartAxis(maxY.clamp(10.0, 99999.0));
    final topY = axis.max;
    final yInterval = math.max(axis.interval, 1.0);
    final axisStyle = TextStyle(fontSize: 10, color: p.textMuted, height: 1.1);
    final yReserved = _axisReservedWidth(['${topY.round()} ms'], axisStyle);
    final timeFmt = isMultiDay ? DateFormat('MM/dd HH:mm') : DateFormat('HH:mm');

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
                reservedSize: yReserved,
                interval: yInterval,
                getTitlesWidget: (v, _) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '${v.round()} ms',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.right,
                    style: axisStyle,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: (maxX - minX) / 3.0,
                getTitlesWidget: (v, _) {
                  if (_isEdgeTimeTick(v, minX, maxX)) {
                    return const SizedBox.shrink();
                  }
                  final dt = DateTime.fromMillisecondsSinceEpoch(v.round()).toLocal();
                  return Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      timeFmt.format(dt),
                      maxLines: 1,
                      softWrap: false,
                      style: axisStyle,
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
