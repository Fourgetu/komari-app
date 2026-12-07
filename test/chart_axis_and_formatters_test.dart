import 'package:material_ui/material_ui.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/app/theme/sao_theme.dart';
import 'package:komari_app/core/utils/formatters.dart';
import 'package:komari_app/features/node_detail/metric_charts.dart';

void main() {
  group('niceChartAxis', () {
    test('counts land on round decimal steps', () {
      final a = niceChartAxis(107);
      expect(a.interval, 50);
      expect(a.max, 150);
    });

    test('ping latency gets round ms ticks', () {
      final a = niceChartAxis(446);
      expect(a.interval, 200);
      expect(a.max, 600);
    });

    test('binary values snap to round MB steps', () {
      const mb = 1024.0 * 1024;
      final a = niceChartAxis(0, fixedMax: 454.1 * mb, binary: true);
      expect(a.interval, 200 * mb);
      expect(a.max, 454.1 * mb, reason: 'fixed max is preserved');
    });

    test('binary values snap to round GB steps', () {
      const gb = 1024.0 * 1024 * 1024;
      final a = niceChartAxis(0, fixedMax: 7.7 * gb, binary: true);
      expect(a.interval, 2 * gb);
    });

    test('binary ticks stay in the unit of the axis top', () {
      const gb = 1024.0 * 1024 * 1024;
      final a = niceChartAxis(0, fixedMax: 1.92 * gb, binary: true);
      expect(a.interval, 0.5 * gb);
    });

    test('empty data still yields a usable axis', () {
      final a = niceChartAxis(0);
      expect(a.max, greaterThan(0));
      expect(a.interval, greaterThan(0));
    });
  });

  group('formatCompactSpeed', () {
    test('uses the same unit symbols as formatSpeed', () {
      expect(KomariFormatters.formatCompactSpeed(1.59 * 1024 * 1024), '1.59MB/s');
      expect(KomariFormatters.formatCompactSpeed(29.1 * 1024), '29.1KB/s');
      expect(KomariFormatters.formatCompactSpeed(228.7 * 1024), '229KB/s');
      expect(KomariFormatters.formatCompactSpeed(940), '940B/s');
      expect(KomariFormatters.formatCompactSpeed(0), '0B/s');
    });
  });

  group('SaoPalette status colours', () {
    test('only skins whose accent is red-ish swap meters to success', () {
      for (final skin in AppSkin.values) {
        for (final b in Brightness.values) {
          final p = SaoPalette.of(skin, b);
          expect(
            p.brandClashesWithDanger,
            skin == AppSkin.sakuraRose,
            reason: '${skin.name} / ${b.name}',
          );
          expect(p.statusOk, isNot(p.danger));
        }
      }
    });
  });
}
