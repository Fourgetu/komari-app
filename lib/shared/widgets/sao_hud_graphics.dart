import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';

/// 270-degree circular arc gauge with centered currency glyph (matching SAO's `资产总值` KPI).
class HudAssetArcGauge extends StatelessWidget {
  const HudAssetArcGauge({
    super.key,
    required this.symbol,
    required this.fraction,
    this.size = 40,
  });

  final String symbol;
  final double fraction;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ArcGaugePainter(
          trackColor: p.rackEmpty,
          startColor: p.brand,
          endColor: p.brandBright,
          fraction: fraction.clamp(0.15, 1.0),
        ),
        child: Center(
          child: Text(
            symbol.length > 1 ? symbol.substring(0, 1) : symbol,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  _ArcGaugePainter({
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    required this.fraction,
  });

  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 3.8;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (math.min(size.width, size.height) - stroke) / 2,
    );
    const startAngle = math.pi * 0.75; // 135 deg
    const sweepFull = math.pi * 1.5; // 270 deg

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepFull, false, trackPaint);

    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepFull,
        colors: [startColor, endColor],
        transform: const GradientRotation(0),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepFull * fraction, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter old) =>
      old.fraction != fraction || old.startColor != startColor;
}

/// 3 vertical CT / CU / CM carrier health bars (matching SAO's `三网丢包` KPI).
class HudCarrierBars extends StatelessWidget {
  const HudCarrierBars({
    super.key,
    required this.ctLoss,
    required this.cuLoss,
    required this.cmLoss,
  });

  final double ctLoss;
  final double cuLoss;
  final double cmLoss;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final items = [
      ('CT', ctLoss),
      ('CU', cuLoss),
      ('CM', cmLoss),
    ];
    return SizedBox(
      width: 44,
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (tag, loss) in items)
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 9,
                  height: 24,
                  decoration: BoxDecoration(
                    color: p.rackEmpty,
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: (loss <= 0 ? 0.22 : (0.18 + loss.clamp(0, 100) / 100.0 * 0.82)),
                    child: Container(
                      decoration: BoxDecoration(
                        color: loss >= 25
                            ? p.danger
                            : (loss >= 8 ? p.warning : p.meterOk),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tag,
                  style: TextStyle(
                    fontSize: 6.5,
                    fontWeight: FontWeight.w700,
                    color: p.brand,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 6-bar equalizer histogram (matching SAO's `平均 CPU` KPI).
class HudCpuEqualizer extends StatelessWidget {
  const HudCpuEqualizer({super.key, required this.bars});

  /// 6 normalized values in `0..100`.
  final List<double> bars;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    const trackHeights = [0.46, 0.76, 0.96, 1.0, 0.80, 0.56];
    final safeBars = List<double>.generate(
      6,
      (i) => i < bars.length ? bars[i].clamp(0, 100) : 4,
    );
    return SizedBox(
      width: 46,
      height: 32,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: 4.8,
              height: 30 * trackHeights[i],
              decoration: BoxDecoration(
                color: p.rackEmpty,
                borderRadius: BorderRadius.circular(2),
              ),
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: (safeBars[i] / 100.0).clamp(0.14, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [p.brand, p.brandBright],
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Smooth dual-line wave sparkline with glowing tip dot (matching SAO's `实时带宽` KPI).
class HudBandwidthWave extends StatelessWidget {
  const HudBandwidthWave({
    super.key,
    required this.upHistory,
    required this.downHistory,
  });

  final List<double> upHistory;
  final List<double> downHistory;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return SizedBox(
      width: 54,
      height: 28,
      child: CustomPaint(
        painter: _WaveSparklinePainter(
          primary: p.brand,
          secondary: p.brandBright,
          up: upHistory,
          down: downHistory,
        ),
      ),
    );
  }
}

class _WaveSparklinePainter extends CustomPainter {
  _WaveSparklinePainter({
    required this.primary,
    required this.secondary,
    required this.up,
    required this.down,
  });

  final Color primary;
  final Color secondary;
  final List<double> up;
  final List<double> down;

  @override
  void paint(Canvas canvas, Size size) {
    final s1 = down.length >= 4 ? down : const [0.35, 0.72, 0.45, 0.25, 0.42, 0.85];
    final s2 = up.length >= 4 ? up : const [0.22, 0.35, 0.62, 0.50, 0.32, 0.48];
    double maxVal = 0.001;
    for (final v in s1) {
      if (v > maxVal) maxVal = v;
    }
    for (final v in s2) {
      if (v > maxVal) maxVal = v;
    }

    Path buildSmooth(List<double> vals, {bool close = false}) {
      final path = Path();
      final pts = <Offset>[];
      for (var i = 0; i < vals.length; i++) {
        final x = size.width * (i / math.max(1, vals.length - 1));
        final norm = (vals[i] / maxVal).clamp(0.08, 0.92);
        final y = size.height * (1.0 - norm);
        pts.add(Offset(x, y));
      }
      path.moveTo(pts.first.dx, pts.first.dy);
      for (var i = 0; i < pts.length - 1; i++) {
        final midX = (pts[i].dx + pts[i + 1].dx) / 2;
        path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
      }
      if (close) {
        path.lineTo(size.width, size.height);
        path.lineTo(0, size.height);
        path.close();
      }
      return path;
    }

    // Soft area fill
    canvas.drawPath(
      buildSmooth(s1, close: true),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [secondary.withValues(alpha: 0.32), secondary.withValues(alpha: 0.02)],
        ).createShader(Offset.zero & size),
    );
    // Secondary faint wave
    canvas.drawPath(
      buildSmooth(s2),
      Paint()
        ..color = secondary.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Primary crisp wave
    canvas.drawPath(
      buildSmooth(s1),
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Glowing endpoint beacon
    final lastNorm = (s1.last / maxVal).clamp(0.08, 0.92);
    final tip = Offset(size.width - 1.5, size.height * (1.0 - lastNorm));
    canvas.drawCircle(tip, 4.0, Paint()..color = secondary.withValues(alpha: 0.35));
    canvas.drawCircle(tip, 2.0, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _WaveSparklinePainter old) =>
      old.primary != primary || old.down != down || old.up != up;
}

/// 7-bar rising mini traffic histogram (matching SAO's `今日流量` KPI).
class HudTrafficMiniBars extends StatelessWidget {
  const HudTrafficMiniBars({super.key, required this.hasData});

  final bool hasData;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    const heights = [0.22, 0.30, 0.25, 0.40, 0.56, 1.0, 0.44];
    const fills = [0.45, 0.45, 0.50, 0.55, 0.72, 0.62, 0.50];
    return SizedBox(
      width: 48,
      height: 30,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < heights.length; i++)
            Container(
              width: 4.0,
              height: 28 * heights[i],
              decoration: BoxDecoration(
                color: p.rackEmpty,
                borderRadius: BorderRadius.circular(1.5),
              ),
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: hasData ? fills[i] : 0.25,
                child: Container(
                  decoration: BoxDecoration(
                    color: i == 5 ? p.brand : p.brandBright,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Stylized bold italic rank glyph (`SSS` / `SS` / `S` / `A` / `B` / `C`) matching SAO's `稳定评分`.
class HudRankBadge extends StatelessWidget {
  const HudRankBadge({super.key, required this.score});

  final double score;

  static String rankLabel(double score) {
    if (score >= 95) return 'SSS';
    if (score >= 90) return 'SS';
    if (score >= 82) return 'S';
    if (score >= 70) return 'A';
    if (score >= 55) return 'B';
    return 'C';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final label = rankLabel(score);
    final color = score >= 82
        ? p.brand
        : (score >= 65 ? p.warning : p.danger);
    return Transform(
      transform: Matrix4.skewX(-0.16),
      alignment: Alignment.centerRight,
      child: Text(
        label,
        style: TextStyle(
          fontSize: label.length >= 3 ? 19 : 21,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: -0.8,
          color: color,
          height: 1.0,
          shadows: [
            Shadow(
              color: color.withValues(alpha: 0.22),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      ),
    );
  }
}

/// Multi-block segmented horizontal track matching SAO's traffic quota & Ping strips.
class SegmentedBlockBar extends StatelessWidget {
  const SegmentedBlockBar({
    super.key,
    required this.percent,
    this.segments = 24,
    this.height = 6.5,
    this.gap = 2.2,
    this.activeColor,
    this.secondaryColor,
    this.trackColor,
    this.radius = 2.0,
  });

  final double percent;
  final int segments;
  final double height;
  final double gap;
  final Color? activeColor;
  final Color? secondaryColor;
  final Color? trackColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final clamped = percent.clamp(0.0, 100.0);
    final primary = activeColor ??
        (clamped >= 90 ? p.danger : (clamped >= 75 ? p.warning : p.meterOk));
    final bright = secondaryColor ??
        (clamped >= 90 ? p.danger : (clamped >= 75 ? p.warning : p.meterOkBright));

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SegmentedBarPainter(
          fraction: clamped / 100.0,
          segments: segments,
          gap: gap,
          primary: primary,
          bright: bright,
          track: trackColor ?? p.rackEmpty,
          radius: radius,
        ),
      ),
    );
  }
}

class _SegmentedBarPainter extends CustomPainter {
  _SegmentedBarPainter({
    required this.fraction,
    required this.segments,
    required this.gap,
    required this.primary,
    required this.bright,
    required this.track,
    required this.radius,
  });

  final double fraction;
  final int segments;
  final double gap;
  final Color primary;
  final Color bright;
  final Color track;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final totalGap = gap * (segments - 1);
    final segW = math.max(1.5, (size.width - totalGap) / segments);
    final filledCount = fraction <= 0 ? 0 : (fraction * segments).ceil().clamp(1, segments);

    for (var i = 0; i < segments; i++) {
      final x = i * (segW + gap);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, segW, size.height),
        Radius.circular(radius),
      );
      final isFilled = i < filledCount;
      final t = segments <= 1 ? 0.0 : i / (segments - 1);
      final paint = Paint()
        ..color = isFilled ? Color.lerp(bright, primary, t)! : track;
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedBarPainter old) =>
      old.fraction != fraction ||
      old.primary != primary ||
      old.track != track ||
      old.segments != segments;
}

/// Crisp 7px horizontal vital track with subtle end dot (SAO `metric-track-canvas` style).
class VitalTrackBar extends StatelessWidget {
  const VitalTrackBar({
    super.key,
    required this.percent,
    this.height = 6.5,
    this.color,
  });

  final double percent;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final clamped = percent.clamp(0.0, 100.0);
    final endColor = color ??
        (clamped >= 88 ? p.danger : (clamped >= 70 ? p.warning : p.meterOk));
    final startColor = color != null
        ? color!.withValues(alpha: 0.75)
        : (clamped >= 88 ? p.danger : (clamped >= 70 ? p.warning : p.meterOkBright));

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        width: double.infinity,
        color: p.rackEmpty,
        alignment: Alignment.centerLeft,
        child: clamped <= 0
            ? const SizedBox.shrink()
            : FractionallySizedBox(
                widthFactor: (clamped / 100.0).clamp(0.03, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [startColor, endColor]),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Dotted live network activity strip (SAO card upload/download pulse track).
class DottedActivityTrack extends StatelessWidget {
  const DottedActivityTrack({
    super.key,
    required this.bytesPerSec,
    required this.color,
  });

  final int bytesPerSec;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    // Log-scale activity level so KB/s through 100+ MB/s all read gracefully.
    final level = bytesPerSec <= 0
        ? 0.0
        : (math.log(bytesPerSec + 1) / math.log(120 * 1024 * 1024)).clamp(0.12, 1.0);
    return SegmentedBlockBar(
      percent: level * 100,
      segments: 14,
      height: 3.5,
      gap: 2.5,
      activeColor: color,
      secondaryColor: color.withValues(alpha: 0.55),
      trackColor: p.borderSubtle,
      radius: 99,
    );
  }
}
