// Model-based estimates from Fourgetu/Komari-Theme-SAO/src/utils/cpuBenchmark.ts.
// The bar indicates the tier, not a measured PassMark score or vCPU capacity.
enum CpuBenchmarkTier {
  s('S', 92, '近代旗舰或高密度计算平台', '旗舰服务器级', '旗舰消费级', '旗舰云计算级'),
  a('A', 76, '近代高性能服务器或桌面平台', '高端服务器级', '高端消费级', '高端云计算级'),
  b('B', 58, '仍具实用价值的主流平台', '中端服务器级', '中端消费级', '云原生 ARM 级'),
  c('C', 38, '较早代际或偏低功耗平台', '入门服务器级', '入门消费级', '入门 ARM 级'),
  d('D', 20, '入门、低功耗或老旧平台', '老旧服务器级', '老旧消费级', '老旧 ARM 级'),
  unknown('?', 0, '型号不足以完成本地近似分级', '未收录', '未收录', '未收录');

  const CpuBenchmarkTier(
    this.letter,
    this.percent,
    this.description,
    this.server,
    this.consumer,
    this.cloud,
  );
  final String letter;
  final int percent;
  final String description;
  final String server;
  final String consumer;
  final String cloud;
}

class CpuBenchmarkRating {
  const CpuBenchmarkRating(this.tier, this.label);

  final CpuBenchmarkTier tier;
  final String label;
  int get percent => tier.percent;
  String get description => tier.description;
}

final _fullWidth = RegExp(r'[！-～]');
final _trademark = RegExp(r'\((?:r|tm|c)\)', caseSensitive: false);
final _suffix = RegExp(
  r'\s+(?:(?:\d+-core )?processor\b|@\s+[\d.]+\s*(?:ghz|mhz)\b).*$',
  caseSensitive: false,
);
final _cpuWord = RegExp(r'\bcpu\b', caseSensitive: false);
final _spaces = RegExp(r'\s+');

String normalizeCpuBenchmarkQuery(String cpuName) => cpuName
    .replaceAllMapped(
      _fullWidth,
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    )
    .replaceAll(_trademark, '')
    .replaceAll(_suffix, '')
    .replaceAll(_cpuWord, '')
    .replaceAll(_spaces, ' ')
    .trim();

String passMarkCpuLookupUrl(String cpuName) {
  final query = normalizeCpuBenchmarkQuery(cpuName);
  return query.isEmpty
      ? 'https://www.cpubenchmark.net/cpu-list/all'
      : 'https://www.cpubenchmark.net/cpu_lookup.php?cpu=${Uri.encodeComponent(query)}';
}

final _epyc = RegExp(r'\bepyc\s+([34789][a-z0-9-]{2,})');
final _nonDigit = RegExp(r'\D');
final _scalable = RegExp(
  r'\bxeon\s+(?:platinum|gold|silver|bronze|max)\s+(\d{4,5})',
);
final _ultra200 = RegExp(r'\bcore\s+ultra\s+[579]\s+2\d{2}');
final _ultra100 = RegExp(r'\bcore\s+ultra\s+[3579]\s+1\d{2}');
final _core = RegExp(r'\bcore\s+i[3579][ -](\d{4,5})');
final _threadripper = RegExp(
  r'\b(?:ryzen\s+)?threadripper(?:\s+pro)?\s+(\d{4})',
);
final _ryzen = RegExp(r'\bryzen\s+[3579]\s+(?:pro\s+)?(\d{4,5})');
final _server = RegExp(r'\b(?:epyc|xeon|opteron|power\d+)\b');
final _consumer = RegExp(
  r'\b(?:core(?:\s+ultra)?|ryzen|threadripper|apple\s+m\d|celeron|pentium|atom|athlon|sempron|amd\s+fx|intel\s+n\d+)\b',
);
final _cloud = RegExp(
  r'\b(?:ampere|ampereone|altra|graviton|neoverse|kunpeng|thunderx|phytium|nvidia\s+grace|cortex|aarch64|armv[89])\b',
);
final _virtual = RegExp(
  r'\b(?:kvm64|qemu|virtual\s+cpu|common\s+kvm|generic\s+cpu)\b',
);
final _lowPower = RegExp(
  r'\b(?:(?:intel\s+)?n(?:50|95|97|100|150|200|250|300|305)|celeron|pentium|atom)\b',
);

// First match wins: specific Xeon generations must precede the family fallback.
final _rules = <(RegExp, CpuBenchmarkTier)>[
  (RegExp(r'\b(?:xeon\s+6|xeon\s+[67]\d{3}[ep])\b'), CpuBenchmarkTier.s),
  (RegExp(r'\bxeon\s+w[ -]?(?:24|34)\d{2}\b'), CpuBenchmarkTier.s),
  (RegExp(r'\bxeon\s+w[ -]?(?:32|33)\d{2}\b'), CpuBenchmarkTier.a),
  (RegExp(r'\bxeon\s+w[ -]?(?:21|22)\d{2}\b'), CpuBenchmarkTier.b),
  (RegExp(r'\bxeon\s+e[ -]?(?:23|24)\d{2}\b'), CpuBenchmarkTier.a),
  (RegExp(r'\bxeon\s+e[ -]?(?:21|22)\d{2}\b'), CpuBenchmarkTier.b),
  (RegExp(r'\bxeon\s+d[ -]?27\d{2}\b'), CpuBenchmarkTier.b),
  (RegExp(r'\bxeon\s+d[ -]?21\d{2}\b'), CpuBenchmarkTier.c),
  (RegExp(r'\bxeon\s+d[ -]?15\d{2}\b'), CpuBenchmarkTier.d),
  (RegExp(r'\bxeon\s+(?:e5|e7)[ -]?\d{4}\s+v4\b'), CpuBenchmarkTier.c),
  (RegExp(r'\bxeon\s+(?:e3|e5|e7)[ -]?\d{4}\b'), CpuBenchmarkTier.d),
  (RegExp(r'\b(?:epyc|xeon)\b'), CpuBenchmarkTier.c),
  (RegExp(r'\bapple\s+m[45]\b'), CpuBenchmarkTier.s),
  (RegExp(r'\bapple\s+m[23]\b'), CpuBenchmarkTier.a),
  (RegExp(r'\bapple\s+m1\b'), CpuBenchmarkTier.b),
  (
    RegExp(r'\b(?:ampereone|graviton\s*4|neoverse[ -]?v2)\b'),
    CpuBenchmarkTier.s,
  ),
  (
    RegExp(r'\b(?:altra\s+max|graviton\s*3|neoverse[ -]?(?:v1|n2))\b'),
    CpuBenchmarkTier.a,
  ),
  (
    RegExp(
      r'\b(?:ampere\s+altra|graviton\s*2|neoverse[ -]?n1|kunpeng\s*920)\b',
    ),
    CpuBenchmarkTier.b,
  ),
  (
    RegExp(r'\b(?:graviton|neoverse|thunderx|phytium|aarch64|armv8|armv9)\b'),
    CpuBenchmarkTier.c,
  ),
  (RegExp(r'\bpower10\b'), CpuBenchmarkTier.a),
  (RegExp(r'\bpower9\b'), CpuBenchmarkTier.b),
  (RegExp(r'\bpower8\b'), CpuBenchmarkTier.c),
  (RegExp(r'\b(?:nvidia\s+grace|cortex[ -]?x\d+)\b'), CpuBenchmarkTier.a),
  (_lowPower, CpuBenchmarkTier.d),
  (
    RegExp(r'\b(?:athlon|sempron|opteron|amd\s+fx|core\s+2)\b'),
    CpuBenchmarkTier.d,
  ),
  (_virtual, CpuBenchmarkTier.d),
];

CpuBenchmarkTier _classify(String name) {
  final epyc = _epyc.firstMatch(name)?[1];
  if (epyc != null) {
    final digits = epyc.replaceAll(_nonDigit, '');
    final generation = int.parse(digits[digits.length - 1]);
    if (digits.startsWith('9') || generation >= 4) return CpuBenchmarkTier.s;
    if (digits.startsWith('8') || generation == 3) return CpuBenchmarkTier.a;
    return generation == 1 ? CpuBenchmarkTier.c : CpuBenchmarkTier.b;
  }

  final scalable = _scalable.firstMatch(name)?[1];
  if (scalable != null) {
    return switch (scalable.substring(0, 2)) {
      '84' || '85' || '64' || '65' || '67' || '69' => CpuBenchmarkTier.s,
      '43' || '53' || '63' || '83' => CpuBenchmarkTier.a,
      '41' || '51' || '61' || '81' => CpuBenchmarkTier.c,
      _ => CpuBenchmarkTier.b,
    };
  }

  if (_ultra200.hasMatch(name)) return CpuBenchmarkTier.s;
  if (_ultra100.hasMatch(name)) return CpuBenchmarkTier.a;
  final core = _core.firstMatch(name)?[1];
  if (core != null) {
    return switch (int.parse(core.substring(0, core.length - 3))) {
      >= 13 => CpuBenchmarkTier.s,
      12 => CpuBenchmarkTier.a,
      >= 10 => CpuBenchmarkTier.b,
      >= 8 => CpuBenchmarkTier.c,
      _ => CpuBenchmarkTier.d,
    };
  }

  final threadripper = _threadripper.firstMatch(name)?[1];
  if (threadripper != null) {
    return switch (int.parse(threadripper[0])) {
      >= 7 => CpuBenchmarkTier.s,
      >= 3 => CpuBenchmarkTier.a,
      _ => CpuBenchmarkTier.b,
    };
  }
  final ryzen = _ryzen.firstMatch(name)?[1];
  if (ryzen != null) {
    return switch (int.parse(ryzen[0])) {
      9 || 7 => CpuBenchmarkTier.s,
      >= 5 => CpuBenchmarkTier.a,
      >= 3 => CpuBenchmarkTier.b,
      _ => CpuBenchmarkTier.c,
    };
  }
  for (final (pattern, tier) in _rules) {
    if (pattern.hasMatch(name)) return tier;
  }
  return CpuBenchmarkTier.unknown;
}

CpuBenchmarkRating cpuBenchmarkRating(String cpuName) {
  final name = normalizeCpuBenchmarkQuery(cpuName).toLowerCase();
  final tier = _classify(name);
  final label = switch (tier) {
    CpuBenchmarkTier.unknown => '未收录',
    _ when _virtual.hasMatch(name) => '虚拟化通用',
    _ when _lowPower.hasMatch(name) => '入门低功耗级',
    _ when _server.hasMatch(name) => tier.server,
    _ when _cloud.hasMatch(name) => tier.cloud,
    _ when _consumer.hasMatch(name) => tier.consumer,
    _ => '通用',
  };
  return CpuBenchmarkRating(tier, label);
}
