import 'dart:math' as math;

import '../../data/models/komari_models.dart';

/// Processed ping sample ready for charting & tooltip inspection.
class ProcessedPingPoint {
  const ProcessedPingPoint({
    required this.time,
    required this.rawMs,
    required this.displayMs,
    required this.isLoss,
    required this.isClamped,
  });

  final DateTime time;

  /// Original latency in ms (`null` when packet was lost).
  final double? rawMs;

  /// Latency plotted on chart (`null` when creating a visual gap break).
  final double? displayMs;

  final bool isLoss;
  final bool isClamped;
}

/// Processes raw Komari ping records (`value < 0` = loss) with optional
/// MAD spike-clipping smoothing ("削峰平滑") and gap bridging ("断点连线").
class PingSeriesProcessor {
  PingSeriesProcessor._();

  static List<ProcessedPingPoint> process(
    List<PingRecord> input, {
    required bool smoothSpikes,
    required bool connectGaps,
    int windowRadius = 4,
  }) {
    if (input.isEmpty) return const [];

    final sorted = List<PingRecord>.from(input)
      ..sort((a, b) => a.time.compareTo(b.time));

    final rawValues = sorted
        .map((r) => r.value < 0 ? null : r.value.toDouble())
        .toList(growable: false);

    final validAll = rawValues.whereType<double>().toList()..sort();
    if (validAll.isEmpty) {
      return sorted
          .map(
            (r) => ProcessedPingPoint(
              time: r.time,
              rawMs: null,
              displayMs: null,
              isLoss: true,
              isClamped: false,
            ),
          )
          .toList(growable: false);
    }

    final globalMed = _medianSorted(validAll);
    final globalMad = _mad(validAll, globalMed);

    // Step 1: Spike clamping (削峰) using local sliding window median + MAD.
    final clamped = List<double?>.filled(sorted.length, null);
    final isClampedFlags = List<bool>.filled(sorted.length, false);

    for (var i = 0; i < sorted.length; i++) {
      final v = rawValues[i];
      if (v == null) continue;
      if (!smoothSpikes) {
        clamped[i] = v;
        continue;
      }

      final start = math.max(0, i - windowRadius);
      final end = math.min(sorted.length - 1, i + windowRadius);
      final neighborhood = <double>[];
      for (var j = start; j <= end; j++) {
        final nv = rawValues[j];
        if (nv != null) neighborhood.add(nv);
      }

      double med = globalMed;
      double mad = globalMad;
      if (neighborhood.length >= 3) {
        neighborhood.sort();
        med = _medianSorted(neighborhood);
        mad = _mad(neighborhood, med);
      }

      // Robust upper cap: avoid flattening organic jitter while removing sharp transient spikes.
      final robustScale = mad * 1.4826;
      final allowance = math.max(
        3.2 * robustScale,
        math.max(med * 0.55, 30.0),
      );
      final cap = med + allowance;

      if (v > cap && cap > 0) {
        clamped[i] = cap;
        isClampedFlags[i] = true;
      } else {
        clamped[i] = v;
      }
    }

    // Step 2: Light 3-point weighted smoothing [0.2, 0.6, 0.2] on valid neighbors.
    final smoothed = List<double?>.filled(sorted.length, null);
    for (var i = 0; i < sorted.length; i++) {
      final cur = clamped[i];
      if (cur == null) continue;
      if (!smoothSpikes) {
        smoothed[i] = cur;
        continue;
      }
      final prev = i > 0 ? clamped[i - 1] : null;
      final next = i < sorted.length - 1 ? clamped[i + 1] : null;
      double weighted = cur * 0.6;
      double weightSum = 0.6;
      if (prev != null) {
        weighted += prev * 0.2;
        weightSum += 0.2;
      }
      if (next != null) {
        weighted += next * 0.2;
        weightSum += 0.2;
      }
      smoothed[i] = weighted / weightSum;
    }

    // Step 3: Emit points honoring `connectGaps` ("断点连线").
    final out = <ProcessedPingPoint>[];
    for (var i = 0; i < sorted.length; i++) {
      final raw = rawValues[i];
      final isLoss = raw == null;
      if (isLoss && connectGaps) {
        continue;
      }
      out.add(
        ProcessedPingPoint(
          time: sorted[i].time,
          rawMs: raw,
          displayMs: isLoss ? null : smoothed[i],
          isLoss: isLoss,
          isClamped: isClampedFlags[i],
        ),
      );
    }
    return out;
  }

  static double _medianSorted(List<double> sorted) {
    final n = sorted.length;
    if (n == 0) return 0;
    final mid = n ~/ 2;
    if (n.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }

  static double _mad(List<double> values, double median) {
    if (values.isEmpty) return 0;
    final devs = values.map((v) => (v - median).abs()).toList()..sort();
    return _medianSorted(devs);
  }
}
