import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/core/utils/cpu_benchmark.dart';

void main() {
  group('cpuBenchmark', () {
    test(
      'normalizes trademarks, core suffixes, and frequency for lookup URLs',
      () {
        expect(
          normalizeCpuBenchmarkQuery(
            'Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz',
          ),
          'Intel Xeon E5-2683 v4',
        );
        expect(
          passMarkCpuLookupUrl('Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz'),
          'https://www.cpubenchmark.net/cpu_lookup.php?cpu=Intel%20Xeon%20E5-2683%20v4',
        );
        expect(
          passMarkCpuLookupUrl(''),
          'https://www.cpubenchmark.net/cpu-list/all',
        );
      },
    );

    test('rates common server, consumer, ARM, and virtual CPUs accurately', () {
      final e5 = cpuBenchmarkRating(
        'Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz',
      );
      expect(e5.tier, CpuBenchmarkTier.c);
      expect(e5.label, '入门服务器级');
      expect(e5.percent, 38);

      final epyc9654 = cpuBenchmarkRating('AMD EPYC 9654 96-Core Processor');
      expect(epyc9654.tier, CpuBenchmarkTier.s);
      expect(epyc9654.label, '旗舰服务器级');
      expect(epyc9654.percent, 92);

      final epyc7763 = cpuBenchmarkRating('AMD EPYC 7763');
      expect(epyc7763.tier, CpuBenchmarkTier.a);
      expect(epyc7763.label, '高端服务器级');
      expect(epyc7763.percent, 76);

      final xeon6338 = cpuBenchmarkRating('Intel Xeon Gold 6338');
      expect(xeon6338.tier, CpuBenchmarkTier.a);
      expect(xeon6338.label, '高端服务器级');
      expect(xeon6338.percent, 76);

      final ryzen7950x = cpuBenchmarkRating('AMD Ryzen 9 7950X');
      expect(ryzen7950x.tier, CpuBenchmarkTier.s);
      expect(ryzen7950x.label, '旗舰消费级');
      expect(ryzen7950x.percent, 92);

      final ampereAltra = cpuBenchmarkRating('Ampere Altra');
      expect(ampereAltra.tier, CpuBenchmarkTier.b);
      expect(ampereAltra.label, '云原生 ARM 级');
      expect(ampereAltra.percent, 58);

      final qemu = cpuBenchmarkRating('QEMU Virtual CPU version 2.5+');
      expect(qemu.tier, CpuBenchmarkTier.d);
      expect(qemu.label, '虚拟化通用');
      expect(qemu.percent, 20);

      final unknown = cpuBenchmarkRating('');
      expect(unknown.tier, CpuBenchmarkTier.unknown);
      expect(unknown.label, '未收录');
      expect(unknown.percent, 0);
    });
  });
}
