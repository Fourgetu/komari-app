import 'dart:math' as math;

/// Utility formatters and normalization helpers tailored for Komari Monitor.
class KomariFormatters {
  KomariFormatters._();

  static const _units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];

  /// Formats a byte count using binary IEC multiples with familiar K/M/G/T labels.
  static String formatBytes(num? bytes, {int decimals = 2}) {
    if (bytes == null || bytes.isNaN || bytes.isInfinite) return '0 B';
    final negative = bytes < 0;
    double value = bytes.abs().toDouble();
    int unitIndex = 0;
    while (value >= 1024 && unitIndex < _units.length - 1) {
      value /= 1024;
      unitIndex++;
    }
    final prefix = negative ? '-' : '';
    if (unitIndex == 0) {
      return '$prefix${value.round()} B';
    }
    final digits = value >= 100 ? math.min(1, decimals) : decimals;
    return '$prefix${value.toStringAsFixed(digits)} ${_units[unitIndex]}';
  }

  /// Formats chart-axis bytes compactly with binary units and three significant digits.
  static String formatAxisBytes(num bytes) {
    if (bytes == 0 || bytes.isNaN || bytes.isInfinite) return '0';

    final negative = bytes < 0;
    var value = bytes.abs().toDouble();
    var unitIndex = 0;
    const units = ['B', 'K', 'M', 'G', 'T', 'P'];
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex++;
    }

    final precision = unitIndex == 0
        ? 0
        : value >= 10
        ? 0
        : value >= 1
        ? 1
        : 2;
    var formatted = value.toStringAsFixed(precision);
    if (formatted.contains('.')) {
      formatted = formatted.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return '${negative ? '-' : ''}$formatted${units[unitIndex]}';
  }

  /// Formats network throughput in bytes/second.
  static String formatSpeed(num? bytesPerSec) {
    if (bytesPerSec == null || bytesPerSec <= 0 || bytesPerSec.isNaN) {
      return '0 B/s';
    }
    return '${formatBytes(bytesPerSec, decimals: 2)}/s';
  }

  /// Formats compact throughput for tight spaces like rack/widget tiles.
  static String formatCompactSpeed(num? bytesPerSec) {
    if (bytesPerSec == null || bytesPerSec <= 0 || bytesPerSec.isNaN) {
      return '0B/s';
    }
    double value = bytesPerSec.toDouble();
    int idx = 0;
    while (value >= 1024 && idx < _units.length - 1) {
      value /= 1024;
      idx++;
    }
    final unit = idx == 0 ? 'B' : _units[idx].substring(0, 1);
    final str = idx == 0
        ? value.round().toString()
        : (value >= 10 ? value.toStringAsFixed(1) : value.toStringAsFixed(2));
    return '$str$unit/s';
  }

  /// Formats uptime seconds into human-readable Chinese duration.
  static String formatUptime(int? seconds) {
    if (seconds == null || seconds <= 0) return '0 分钟';
    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    if (days >= 7) return '$days 天';
    if (days > 0) return '$days 天 $hours 时';
    if (hours > 0) return '$hours 时 $mins 分';
    return '${math.max(1, mins)} 分钟';
  }

  /// Formats millisecond ping latency. Values < 0 signify packet loss.
  static String formatLatency(num? ms, {int decimals = 1}) {
    if (ms == null || ms < 0 || ms.isNaN) return '--';
    return '${ms.toStringAsFixed(decimals)} ms';
  }

  /// Formats percentage (0..100).
  static String formatPercent(num? pct, {int decimals = 1}) {
    if (pct == null || pct.isNaN || pct.isInfinite) return '0%';
    final clamped = pct.clamp(0, 100);
    return '${clamped.toStringAsFixed(decimals)}%';
  }

  /// Computes used bytes against Komari's `traffic_limit_type` (`sum|max|min|up|down`).
  static int computeUsedTraffic(int up, int down, String? limitType) {
    final safeUp = math.max(0, up);
    final safeDown = math.max(0, down);
    switch ((limitType ?? 'max').toLowerCase().trim()) {
      case 'sum':
      case 'total':
      case 'both':
        return safeUp + safeDown;
      case 'min':
        return math.min(safeUp, safeDown);
      case 'up':
        return safeUp;
      case 'down':
        return safeDown;
      case 'max':
      default:
        return math.max(safeUp, safeDown);
    }
  }

  /// Returns integer days remaining until expiration (negative if expired, null if none/zero time).
  static int? daysUntilExpiry(DateTime? expiredAt, {DateTime? now}) {
    if (expiredAt == null) return null;
    if (expiredAt.year <= 1971) return null;
    final ref = (now ?? DateTime.now()).toUtc();
    final diff = expiredAt.toUtc().difference(ref);
    if (diff.inSeconds >= 0) {
      return (diff.inSeconds / 86400).ceil();
    }
    return (diff.inSeconds / 86400).floor();
  }

  /// Formats expiry badge label.
  static String formatExpiryLabel(DateTime? expiredAt, {bool autoRenewal = false}) {
    final days = daysUntilExpiry(expiredAt);
    if (days == null) return '长期';
    if (days < 0) return '已过期 ${-days} 天';
    if (days == 0) return '今日到期';
    if (days > 3650) return '长期';
    return autoRenewal ? '$days 天 · 续' : '剩 $days 天';
  }

  /// Normalizes Komari `region` (which may be a flag emoji like `🇺🇸` or ISO code like `US`).
  static String normalizeRegionCode(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'OTHER';

    final runes = trimmed.runes.toList();
    // Regional indicator symbols: U+1F1E6 ('A') .. U+1F1FF ('Z')
    final indicators = <int>[];
    for (final r in runes) {
      if (r >= 0x1F1E6 && r <= 0x1F1FF) {
        indicators.add(r);
      }
    }
    if (indicators.length >= 2) {
      final c1 = String.fromCharCode(0x41 + (indicators[0] - 0x1F1E6));
      final c2 = String.fromCharCode(0x41 + (indicators[1] - 0x1F1E6));
      return '$c1$c2';
    }

    final ascii = trimmed.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    if (ascii.length == 2) return ascii;
    if (ascii.length >= 2) {
      final mapped = _regionNameMap[ascii];
      if (mapped != null) return mapped;
      return ascii.substring(0, math.min(4, ascii.length));
    }
    return trimmed;
  }

  static const _regionNameMap = {
    'USA': 'US',
    'UNITEDSTATES': 'US',
    'HONGKONG': 'HK',
    'JAPAN': 'JP',
    'SINGAPORE': 'SG',
    'GERMANY': 'DE',
    'MALAYSIA': 'MY',
    'CHINA': 'CN',
    'TAIWAN': 'TW',
    'KOREA': 'KR',
    'UNITEDKINGDOM': 'GB',
    'UK': 'GB',
    'FRANCE': 'FR',
    'NETHERLANDS': 'NL',
    'CANADA': 'CA',
    'AUSTRALIA': 'AU',
    'RUSSIA': 'RU',
    'INDIA': 'IN',
  };

  /// Converts a 2-letter ISO code into a flag emoji (e.g. `US` -> `🇺🇸`).
  static String regionFlagEmoji(String? raw) {
    final code = normalizeRegionCode(raw);
    if (code.length == 2 && RegExp(r'^[A-Z]{2}$').hasMatch(code)) {
      final first = 0x1F1E6 + (code.codeUnitAt(0) - 0x41);
      final second = 0x1F1E6 + (code.codeUnitAt(1) - 0x41);
      return String.fromCharCodes([first, second]);
    }
    return '🌐';
  }

  /// Normalizes a currency sign or string into an ISO 4217 code.
  static String normalizeCurrencyCode(String? raw) {
    final s = (raw ?? r'$').trim().toUpperCase();
    switch (s) {
      case r'$':
      case r'US$':
      case 'USD':
        return 'USD';
      case '¥':
      case '￥':
      case 'RMB':
      case 'CNY':
        return 'CNY';
      case '€':
      case 'EUR':
        return 'EUR';
      case '£':
      case 'GBP':
        return 'GBP';
      case r'HK$':
      case 'HKD':
        return 'HKD';
      case r'NT$':
      case 'TWD':
        return 'TWD';
      case r'S$':
      case 'SGD':
        return 'SGD';
      case 'JP¥':
      case 'JPY':
        return 'JPY';
      case '₩':
      case 'KRW':
        return 'KRW';
      case r'C$':
      case 'CAD':
        return 'CAD';
      case r'A$':
      case 'AUD':
        return 'AUD';
      case '₽':
      case 'RUB':
        return 'RUB';
      default:
        return s.length == 3 ? s : 'USD';
    }
  }

  static String currencySymbol(String code) {
    switch (normalizeCurrencyCode(code)) {
      case 'CNY':
        return '¥';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'HKD':
        return r'HK$';
      case 'JPY':
        return 'JP¥';
      case 'SGD':
        return r'S$';
      case 'TWD':
        return r'NT$';
      case 'USD':
      default:
        return r'$';
    }
  }

  /// Normalizes a user-provided Komari server URL.
  static String normalizeBaseUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// Chinese greeting based on local hour of day.
  static String greetingForHour(int hour) {
    if (hour < 6) return '凌晨好';
    if (hour < 11) return '早上好';
    if (hour < 14) return '中午好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }

  /// Bandwidth intensity tag matching SAO theme semantics.
  static String bandwidthRatingLabel(num totalBytesPerSec) {
    final mbps = (totalBytesPerSec * 8) / (1000 * 1000);
    if (mbps < 0.2) return '空闲';
    if (mbps < 50) return '轻载';
    if (mbps < 250) return '中载';
    if (mbps < 1000) return '高载';
    return '峰值';
  }

  /// Computes a composite 0..100 stability score for the cluster or a node.
  static double computeStabilityScore({
    required double onlineRatio,
    required double avgLossPercent,
    required double avgCpuPercent,
    double avgTail = 0,
  }) {
    final onlineScore = onlineRatio.clamp(0.0, 1.0) * 50.0;
    final lossPenalty = (avgLossPercent.clamp(0.0, 100.0) * 0.5).clamp(0.0, 28.0);
    final cpuPenalty = math.max(0.0, avgCpuPercent - 60.0) * 0.3;
    final jitterPenalty = (avgTail.clamp(0.0, 5.0) * 2.0).clamp(0.0, 10.0);
    final raw = onlineScore + 50.0 - lossPenalty - cpuPenalty - jitterPenalty;
    return raw.clamp(0.0, 100.0);
  }

  /// Short friendly OS badge name.
  static String shortOsName(String? os) {
    final raw = (os ?? '').trim();
    if (raw.isEmpty) return 'Linux';
    final lower = raw.toLowerCase();
    if (lower.contains('ubuntu')) return 'Ubuntu';
    if (lower.contains('debian')) return 'Debian';
    if (lower.contains('alpine')) return 'Alpine';
    if (lower.contains('centos')) return 'CentOS';
    if (lower.contains('rocky')) return 'Rocky';
    if (lower.contains('alma')) return 'Alma';
    if (lower.contains('fedora')) return 'Fedora';
    if (lower.contains('arch')) return 'Arch';
    if (lower.contains('windows')) return 'Windows';
    if (lower.contains('freebsd')) return 'FreeBSD';
    if (lower.contains('darwin') || lower.contains('mac')) return 'macOS';
    if (lower.contains('openwrt')) return 'OpenWrt';
    return raw.split(' ').first;
  }

  /// Parses Go RFC3339 timestamps safely, returning null for empty/zero dates.
  static DateTime? parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.year <= 1 ? null : raw;
    if (raw is int) {
      if (raw <= 0) return null;
      return raw > 1000000000000
          ? DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(raw * 1000, isUtc: true);
    }
    final s = raw.toString().trim();
    if (s.isEmpty || s.startsWith('0001-01-01')) return null;
    return DateTime.tryParse(s);
  }

  static double toDouble(dynamic v, [double fallback = 0.0]) {
    if (v == null) return fallback;
    if (v is num) return v.isNaN || v.isInfinite ? fallback : v.toDouble();
    return double.tryParse(v.toString()) ?? fallback;
  }

  static int toInt(dynamic v, [int fallback = 0]) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.isNaN || v.isInfinite ? fallback : v.round();
    return int.tryParse(v.toString()) ??
        double.tryParse(v.toString())?.round() ??
        fallback;
  }
}
