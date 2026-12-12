import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/core/utils/cpu_benchmark.dart';

void main() {
  group('normalizeCpuBenchmarkQuery & PassMark URL', () {
    test('cleans trademarks, CPU word, frequency and core suffixes', () {
      expect(
        normalizeCpuBenchmarkQuery(
          'Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz',
        ),
        'Intel Xeon E5-2683 v4',
      );
      expect(
        normalizeCpuBenchmarkQuery('AMD EPYC 9654 96-Core Processor'),
        'AMD EPYC 9654',
      );
      expect(
        normalizeCpuBenchmarkQuery('Intel® Core™ i7-12700K Processor'),
        'Intel Core i7-12700K',
      );
    });

    test('builds PassMark lookup URL and fallback', () {
      expect(
        getPassMarkCpuLookupUrl('Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz'),
        'https://www.cpubenchmark.net/cpu_lookup.php?cpu=Intel%20Xeon%20E5-2683%20v4',
      );
      expect(
        getPassMarkCpuLookupUrl('   '),
        'https://www.cpubenchmark.net/cpu-list/all',
      );
    });
  });

  group('getCpuBenchmarkRating', () {
    test('rates Xeon E5 v4 / v3 / v2 accurately (matches screenshot example)', () {
      final v4 = getCpuBenchmarkRating(
        'Intel(R) Xeon(R) CPU E5-2683 v4 @ 2.10GHz',
      );
      expect(v4.tier, CpuBenchmarkTier.c);
      expect(v4.tier.percent, 38);
      expect(v4.label, '入门服务器级');

      final v3 = getCpuBenchmarkRating(
        'Intel(R) Xeon(R) CPU E5-2680 v3 @ 2.50GHz',
      );
      expect(v3.tier, CpuBenchmarkTier.d);
      expect(v3.label, '老旧服务器级');

      final e3 = getCpuBenchmarkRating('Intel(R) Xeon(R) CPU E3-1230 v2');
      expect(e3.tier, CpuBenchmarkTier.d);
      expect(e3.label, '老旧服务器级');
    });

    test('rates AMD EPYC generations', () {
      expect(
        getCpuBenchmarkRating('AMD EPYC 9654 96-Core Processor').tier,
        CpuBenchmarkTier.s,
      );
      expect(
        getCpuBenchmarkRating('AMD EPYC 9654 96-Core Processor').label,
        '旗舰服务器级',
      );
      expect(
        getCpuBenchmarkRating('AMD EPYC 7763 64-Core Processor').tier,
        CpuBenchmarkTier.a,
      );
      expect(
        getCpuBenchmarkRating('AMD EPYC 7502P 32-Core Processor').tier,
        CpuBenchmarkTier.b,
      );
      expect(
        getCpuBenchmarkRating('AMD EPYC 7401P 24-Core Processor').tier,
        CpuBenchmarkTier.c,
      );
    });

    test('rates Intel Xeon Scalable generations', () {
      expect(
        getCpuBenchmarkRating('Intel(R) Xeon(R) Platinum 8480+').tier,
        CpuBenchmarkTier.s,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Xeon(R) Gold 6338 CPU @ 2.00GHz').tier,
        CpuBenchmarkTier.a,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Xeon(R) Silver 4214 CPU @ 2.20GHz').tier,
        CpuBenchmarkTier.b,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Xeon(R) Gold 6148 CPU @ 2.40GHz').tier,
        CpuBenchmarkTier.c,
      );
    });

    test('rates Intel Core / Core Ultra and AMD Ryzen / Threadripper', () {
      final ultra = getCpuBenchmarkRating('Intel Core Ultra 9 285K');
      expect(ultra.tier, CpuBenchmarkTier.s);
      expect(ultra.label, '旗舰消费级');

      expect(
        getCpuBenchmarkRating('Intel(R) Core(TM) i9-14900K').tier,
        CpuBenchmarkTier.s,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Core(TM) i7-12700K').tier,
        CpuBenchmarkTier.a,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Core(TM) i5-10400').tier,
        CpuBenchmarkTier.b,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Core(TM) i5-8400').tier,
        CpuBenchmarkTier.c,
      );
      expect(
        getCpuBenchmarkRating('Intel(R) Core(TM) i7-6700K').tier,
        CpuBenchmarkTier.d,
      );

      expect(
        getCpuBenchmarkRating('AMD Ryzen 9 9950X 16-Core Processor').tier,
        CpuBenchmarkTier.s,
      );
      expect(
        getCpuBenchmarkRating('AMD Ryzen 9 7950X 16-Core Processor').tier,
        CpuBenchmarkTier.s,
      );
      expect(
        getCpuBenchmarkRating('AMD Ryzen 7 5800X 8-Core Processor').tier,
        CpuBenchmarkTier.a,
      );
      expect(
        getCpuBenchmarkRating('AMD Ryzen 5 3600 6-Core Processor').tier,
        CpuBenchmarkTier.b,
      );
      expect(
        getCpuBenchmarkRating('AMD Ryzen Threadripper PRO 7995WX').tier,
        CpuBenchmarkTier.s,
      );
    });

    test('rates Cloud ARM, Apple Silicon, low-power, virtual and unknown CPUs', () {
      final armS = getCpuBenchmarkRating('AmpereOne A192-32X');
      expect(armS.tier, CpuBenchmarkTier.s);
      expect(armS.label, '旗舰云计算级');

      final armB = getCpuBenchmarkRating('Ampere Altra Q80-30');
      expect(armB.tier, CpuBenchmarkTier.b);
      expect(armB.label, '云原生 ARM 级');

      final appleM4 = getCpuBenchmarkRating('Apple M4 Max');
      expect(appleM4.tier, CpuBenchmarkTier.s);
      expect(appleM4.label, '旗舰消费级');

      final n100 = getCpuBenchmarkRating('Intel(R) N100');
      expect(n100.tier, CpuBenchmarkTier.d);
      expect(n100.label, '入门低功耗级');

      final virt = getCpuBenchmarkRating('QEMU Virtual CPU version 2.5+');
      expect(virt.tier, CpuBenchmarkTier.d);
      expect(virt.label, '虚拟化通用');

      final unknown = getCpuBenchmarkRating('');
      expect(unknown.tier, CpuBenchmarkTier.unknown);
      expect(unknown.tier.percent, 0);
      expect(unknown.label, '未收录');
    });
  });
}
