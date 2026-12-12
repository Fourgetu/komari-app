/// Offline CPU model-generation tier estimator and PassMark lookup URL helper,
/// ported from `komari-theme-Glassmorphism`'s `src/utils/cpuBenchmark.ts`.
library;

enum CpuBenchmarkTier {
  s('S', 92),
  a('A', 76),
  b('B', 58),
  c('C', 38),
  d('D', 20),
  unknown('?', 0);

  const CpuBenchmarkTier(this.code, this.percent);

  final String code;
  final int percent;

  double get fraction => percent / 100.0;
}

class CpuBenchmarkRating {
  const CpuBenchmarkRating({
    required this.tier,
    required this.label,
    required this.description,
  });

  final CpuBenchmarkTier tier;
  final String label;
  final String description;

  CpuBenchmarkRating copyWith({
    CpuBenchmarkTier? tier,
    String? label,
    String? description,
  }) => CpuBenchmarkRating(
    tier: tier ?? this.tier,
    label: label ?? this.label,
    description: description ?? this.description,
  );
}

final _trademarkPattern = RegExp(r'\((?:r|tm|c)\)|[®™©]', caseSensitive: false);
final _cpuWordPattern = RegExp(r'\bcpu\b', caseSensitive: false);
final _coreSuffixPattern = RegExp(
  r'\s+\d+-core processor\b.*$',
  caseSensitive: false,
);
final _processorSuffixPattern = RegExp(
  r'\s+processor\b.*$',
  caseSensitive: false,
);
final _frequencySuffixPattern = RegExp(
  r'\s+@\s+[\d.]+\s*(?:ghz|mhz)\b.*$',
  caseSensitive: false,
);
final _whitespacePattern = RegExp(r'\s+');
final _nonDigitPattern = RegExp(r'\D');

final _amdEpycModelPattern = RegExp(
  r'\bepyc\s+([34789][a-z0-9-]{2,})',
  caseSensitive: false,
);
final _intelScalableModelPattern = RegExp(
  r'\bxeon\s+(?:platinum|gold|silver|bronze|max)\s+(\d{4,5})',
  caseSensitive: false,
);
final _intelCoreUltra200Pattern = RegExp(
  r'\bcore\s+ultra\s+[579]\s+2\d{2}',
  caseSensitive: false,
);
final _intelCoreUltra100Pattern = RegExp(
  r'\bcore\s+ultra\s+[3579]\s+1\d{2}',
  caseSensitive: false,
);
final _intelCoreModelPattern = RegExp(
  r'\bcore\s+i[3579][ -](\d{4,5})',
  caseSensitive: false,
);
final _amdThreadripperModelPattern = RegExp(
  r'\b(?:ryzen\s+)?threadripper(?:\s+pro)?\s+(\d{4})',
  caseSensitive: false,
);
final _amdRyzenModelPattern = RegExp(
  r'\bryzen\s+[3579]\s+(?:pro\s+)?(\d{4,5})',
  caseSensitive: false,
);

final _serverCpuPattern = RegExp(
  r'\b(?:epyc|xeon|opteron|power\d+)\b',
  caseSensitive: false,
);
final _consumerCpuPattern = RegExp(
  r'\b(?:core(?:\s+ultra)?|ryzen|threadripper|apple\s+m\d|celeron|pentium|atom|athlon|sempron|amd\s+fx|intel\s+n\d+)\b',
  caseSensitive: false,
);
final _cloudArmCpuPattern = RegExp(
  r'\b(?:ampere|ampereone|altra|graviton|neoverse|kunpeng|thunderx|phytium|nvidia\s+grace|cortex|aarch64|armv[89])\b',
  caseSensitive: false,
);
final _virtualCpuPattern = RegExp(
  r'\b(?:kvm64|qemu|virtual\s+cpu|common\s+kvm|generic\s+cpu)\b',
  caseSensitive: false,
);
final _lowPowerCpuPattern = RegExp(
  r'\b(?:(?:intel\s+)?n(?:50|95|97|100|150|200|250|300|305)|celeron|pentium|atom)\b',
  caseSensitive: false,
);

const Map<CpuBenchmarkTier, ({String label, String description})> _tierDetails =
    {
      CpuBenchmarkTier.s: (label: '顶级', description: '近代旗舰或高密度计算平台'),
      CpuBenchmarkTier.a: (label: '高性能', description: '近代高性能服务器或桌面平台'),
      CpuBenchmarkTier.b: (label: '主流', description: '仍具实用价值的主流平台'),
      CpuBenchmarkTier.c: (label: '较旧平台', description: '较早代际或偏低功耗平台'),
      CpuBenchmarkTier.d: (label: '入门/老旧', description: '入门、低功耗或老旧平台'),
      CpuBenchmarkTier.unknown: (label: '未收录', description: '型号不足以完成本地近似分级'),
    };

CpuBenchmarkRating _rating(CpuBenchmarkTier tier) {
  final detail = _tierDetails[tier]!;
  return CpuBenchmarkRating(
    tier: tier,
    label: detail.label,
    description: detail.description,
  );
}

const List<String> _serverLabels = [
  '旗舰服务器级',
  '高端服务器级',
  '中端服务器级',
  '入门服务器级',
  '老旧服务器级',
];
const List<String> _consumerLabels = [
  '旗舰消费级',
  '高端消费级',
  '中端消费级',
  '入门消费级',
  '老旧消费级',
];
const List<String> _cloudLabels = [
  '旗舰云计算级',
  '高端云计算级',
  '云原生 ARM 级',
  '入门 ARM 级',
  '老旧 ARM 级',
];

CpuBenchmarkRating _contextualizeRating(
  String name,
  CpuBenchmarkRating result,
) {
  if (result.tier == CpuBenchmarkTier.unknown) return result;
  final tierIndex = switch (result.tier) {
    CpuBenchmarkTier.s => 0,
    CpuBenchmarkTier.a => 1,
    CpuBenchmarkTier.b => 2,
    CpuBenchmarkTier.c => 3,
    CpuBenchmarkTier.d => 4,
    CpuBenchmarkTier.unknown => -1,
  };

  if (_virtualCpuPattern.hasMatch(name)) {
    return result.copyWith(label: '虚拟化通用');
  }
  if (_lowPowerCpuPattern.hasMatch(name)) {
    return result.copyWith(label: '入门低功耗级');
  }
  if (_serverCpuPattern.hasMatch(name)) {
    return result.copyWith(label: _serverLabels[tierIndex]);
  }
  if (_cloudArmCpuPattern.hasMatch(name)) {
    return result.copyWith(label: _cloudLabels[tierIndex]);
  }
  if (_consumerCpuPattern.hasMatch(name)) {
    return result.copyWith(label: _consumerLabels[tierIndex]);
  }
  return result.copyWith(label: '通用');
}

String _digitsFromModel(String model) => model.replaceAll(_nonDigitPattern, '');

CpuBenchmarkRating? _rateAmdEpyc(String name) {
  final match = _amdEpycModelPattern.firstMatch(name);
  if (match == null) return null;

  final digits = _digitsFromModel(match.group(1) ?? '');
  if (digits.isEmpty) return _rating(CpuBenchmarkTier.b);
  final family = int.tryParse(digits[0]) ?? 0;
  final generation = int.tryParse(digits[digits.length - 1]) ?? 0;

  if (family == 9 || generation >= 4) return _rating(CpuBenchmarkTier.s);
  if (family == 8 || generation == 3) return _rating(CpuBenchmarkTier.a);
  if (generation == 2) return _rating(CpuBenchmarkTier.b);
  if (generation == 1) return _rating(CpuBenchmarkTier.c);
  return _rating(CpuBenchmarkTier.b);
}

CpuBenchmarkRating? _rateIntelScalable(String name) {
  final match = _intelScalableModelPattern.firstMatch(name);
  if (match == null) return null;

  final sku = match.group(1) ?? '';
  if (sku.length < 2) return _rating(CpuBenchmarkTier.b);
  final prefix = int.tryParse(sku.substring(0, 2)) ?? 0;

  if (const {84, 85, 64, 65, 67, 69}.contains(prefix)) {
    return _rating(CpuBenchmarkTier.s);
  }
  if (const {43, 53, 63, 83}.contains(prefix)) {
    return _rating(CpuBenchmarkTier.a);
  }
  if (const {42, 52, 62, 82}.contains(prefix)) {
    return _rating(CpuBenchmarkTier.b);
  }
  if (const {41, 51, 61, 81}.contains(prefix)) {
    return _rating(CpuBenchmarkTier.c);
  }
  return _rating(CpuBenchmarkTier.b);
}

CpuBenchmarkRating? _rateIntelCore(String name) {
  if (_intelCoreUltra200Pattern.hasMatch(name)) {
    return _rating(CpuBenchmarkTier.s);
  }
  if (_intelCoreUltra100Pattern.hasMatch(name)) {
    return _rating(CpuBenchmarkTier.a);
  }

  final match = _intelCoreModelPattern.firstMatch(name);
  if (match == null) return null;

  final sku = match.group(1) ?? '';
  if (sku.isEmpty) return null;
  final generation = sku.length >= 5
      ? (int.tryParse(sku.substring(0, 2)) ?? 0)
      : (int.tryParse(sku[0]) ?? 0);

  if (generation >= 13) return _rating(CpuBenchmarkTier.s);
  if (generation == 12) return _rating(CpuBenchmarkTier.a);
  if (generation >= 10) return _rating(CpuBenchmarkTier.b);
  if (generation >= 8) return _rating(CpuBenchmarkTier.c);
  return _rating(CpuBenchmarkTier.d);
}

CpuBenchmarkRating? _rateAmdRyzen(String name) {
  final threadripper = _amdThreadripperModelPattern.firstMatch(name);
  if (threadripper != null) {
    final sku = threadripper.group(1) ?? '';
    final generation = sku.isNotEmpty ? (int.tryParse(sku[0]) ?? 0) : 0;
    if (generation >= 7) return _rating(CpuBenchmarkTier.s);
    if (generation >= 3) return _rating(CpuBenchmarkTier.a);
    return _rating(CpuBenchmarkTier.b);
  }

  final match = _amdRyzenModelPattern.firstMatch(name);
  if (match == null) return null;

  final sku = match.group(1) ?? '';
  final generation = sku.isNotEmpty ? (int.tryParse(sku[0]) ?? 0) : 0;
  if (generation >= 9 || generation == 7) return _rating(CpuBenchmarkTier.s);
  if (generation >= 5) return _rating(CpuBenchmarkTier.a);
  if (generation >= 3) return _rating(CpuBenchmarkTier.b);
  return _rating(CpuBenchmarkTier.c);
}

class _CpuTierRule {
  const _CpuTierRule(this.pattern, this.tier);

  final RegExp pattern;
  final CpuBenchmarkTier tier;
}

final List<_CpuTierRule> _cpuTierRules = [
  _CpuTierRule(
    RegExp(r'\b(?:xeon\s+6|xeon\s+[67]\d{3}[ep])\b', caseSensitive: false),
    CpuBenchmarkTier.s,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+w[ -]?(?:24|34)\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.s,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+w[ -]?(?:32|33)\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+w[ -]?(?:21|22)\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+e[ -]?24\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+e[ -]?23\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+e[ -]?(?:21|22)\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+d[ -]?27\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+d[ -]?21\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.c,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+d[ -]?15\d{2}\b', caseSensitive: false),
    CpuBenchmarkTier.d,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+(?:e5|e7)[ -]?\d{4}\s+v4\b', caseSensitive: false),
    CpuBenchmarkTier.c,
  ),
  _CpuTierRule(
    RegExp(r'\bxeon\s+(?:e5|e7)[ -]?\d{4}\s+v3\b', caseSensitive: false),
    CpuBenchmarkTier.d,
  ),
  _CpuTierRule(
    RegExp(
      r'\bxeon\s+(?:e3|e5|e7)[ -]?\d{4}(?:\s+v[12])?\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.d,
  ),
  _CpuTierRule(
    RegExp(r'\b(?:epyc|xeon)\b', caseSensitive: false),
    CpuBenchmarkTier.c,
  ),
  _CpuTierRule(
    RegExp(
      r'\bapple\s+m[45](?:\s+(?:pro|max|ultra))?\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.s,
  ),
  _CpuTierRule(
    RegExp(r'\bapple\s+m3(?:\s+(?:pro|max|ultra))?\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bapple\s+m2(?:\s+(?:pro|max|ultra))?\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bapple\s+m1(?:\s+(?:pro|max|ultra))?\b', caseSensitive: false),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:ampereone|graviton\s*4|neoverse[ -]?v2)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.s,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:altra\s+max|graviton\s*3|neoverse[ -]?(?:v1|n2))\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:ampere\s+altra|graviton\s*2|neoverse[ -]?n1|kunpeng\s*920)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:graviton|neoverse|thunderx|phytium|aarch64|armv8|armv9)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.c,
  ),
  _CpuTierRule(
    RegExp(r'\bpower10\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(r'\bpower9\b', caseSensitive: false),
    CpuBenchmarkTier.b,
  ),
  _CpuTierRule(
    RegExp(r'\bpower8\b', caseSensitive: false),
    CpuBenchmarkTier.c,
  ),
  _CpuTierRule(
    RegExp(r'\b(?:nvidia\s+grace|cortex[ -]?x\d+)\b', caseSensitive: false),
    CpuBenchmarkTier.a,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:intel\s+)?n(?:50|95|97|100|150|200|250|300|305)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.d,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:celeron|pentium|atom|athlon|sempron|opteron|amd\s+fx|core\s+2)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.d,
  ),
  _CpuTierRule(
    RegExp(
      r'\b(?:kvm64|qemu|virtual\s+cpu|common\s+kvm|generic\s+cpu)\b',
      caseSensitive: false,
    ),
    CpuBenchmarkTier.d,
  ),
];

String _toHalfWidthAscii(String input) {
  final sb = StringBuffer();
  for (final code in input.runes) {
    if (code == 0x3000) {
      sb.writeCharCode(0x20);
    } else if (code >= 0xFF01 && code <= 0xFF5E) {
      sb.writeCharCode(code - 0xFEE0);
    } else {
      sb.writeCharCode(code);
    }
  }
  return sb.toString();
}

/// Cleans a raw `/proc/cpuinfo` model string into a PassMark lookup query.
String normalizeCpuBenchmarkQuery(String cpuName) {
  return _toHalfWidthAscii(cpuName)
      .replaceAll(_trademarkPattern, '')
      .replaceAll(_coreSuffixPattern, '')
      .replaceAll(_processorSuffixPattern, '')
      .replaceAll(_frequencySuffixPattern, '')
      .replaceAll(_cpuWordPattern, '')
      .replaceAll(_whitespacePattern, ' ')
      .trim();
}

/// Returns the public PassMark CPU Mark lookup URL for [cpuName].
String getPassMarkCpuLookupUrl(String cpuName) {
  final query = normalizeCpuBenchmarkQuery(cpuName);
  return query.isNotEmpty
      ? 'https://www.cpubenchmark.net/cpu_lookup.php?cpu=${Uri.encodeComponent(query)}'
      : 'https://www.cpubenchmark.net/cpu-list/all';
}

/// Estimates an approximate generation-based CPU tier (`S / A / B / C / D / ?`)
/// and contextual Chinese label completely offline.
CpuBenchmarkRating getCpuBenchmarkRating(String cpuName) {
  final name = normalizeCpuBenchmarkQuery(cpuName);
  if (name.isEmpty || name == '-') {
    return _rating(CpuBenchmarkTier.unknown);
  }

  CpuBenchmarkRating? matched =
      _rateAmdEpyc(name) ??
      _rateIntelScalable(name) ??
      _rateIntelCore(name) ??
      _rateAmdRyzen(name);

  if (matched == null) {
    var fallbackTier = CpuBenchmarkTier.unknown;
    for (final rule in _cpuTierRules) {
      if (rule.pattern.hasMatch(name)) {
        fallbackTier = rule.tier;
        break;
      }
    }
    matched = _rating(fallbackTier);
  }

  return _contextualizeRating(name, matched);
}
