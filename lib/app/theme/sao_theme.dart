import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Built-in native visual skins.
///
/// Each skin ships complete Light + Dark palettes, a 4-step heatmap ramp,
/// geometry tokens (card radius, border weight, shadow feel), and server
/// theme name auto-matching against Komari's `/api/public` `theme` field.
enum AppSkin {
  saoAurora,
  saoEmerald,
  purCarte,
  official,
  cyberNeon,
  sakuraRose;

  String get displayName => switch (this) {
    AppSkin.saoAurora => 'SAO 极光青绿',
    AppSkin.saoEmerald => 'SAO 翡翠森林',
    AppSkin.purCarte => 'PurCarte 晴空',
    AppSkin.official => 'Komari 官方极简',
    AppSkin.cyberNeon => 'Cyber 赛博终端',
    AppSkin.sakuraRose => 'Sakura 暖樱珊瑚',
  };

  String get shortTag => switch (this) {
    AppSkin.saoAurora => 'SAO · Aurora',
    AppSkin.saoEmerald => 'SAO · Emerald',
    AppSkin.purCarte => 'PurCarte',
    AppSkin.official => 'Official',
    AppSkin.cyberNeon => 'Cyber',
    AppSkin.sakuraRose => 'Sakura',
  };

  String get description => switch (this) {
    AppSkin.saoAurora => '1:1 还原 SAO v2.5.2 极光青绿配色与 HUD 微图',
    AppSkin.saoEmerald => '清爽翡翠绿白卡片，柔和低饱和护眼',
    AppSkin.purCarte => '通透天青靛蓝渐变点缀，大圆角轻盈卡片',
    AppSkin.official => '黑白锌灰高对比度，干练锐利小圆角',
    AppSkin.cyberNeon => '极客霓虹青电光指示灯，紧凑战术边框',
    AppSkin.sakuraRose => '暖调奶油画布配珊瑚绯红，柔和亲切',
  };

  static AppSkin fromString(String? raw) => switch (raw) {
    'saoEmerald' => AppSkin.saoEmerald,
    'purCarte' => AppSkin.purCarte,
    'official' => AppSkin.official,
    'cyberNeon' => AppSkin.cyberNeon,
    'sakuraRose' => AppSkin.sakuraRose,
    _ => AppSkin.saoAurora,
  };

  /// Automatically resolves the closest built-in native skin from a Komari
  /// server's `/api/public` `theme` string.
  static AppSkin matchServerTheme(String? serverTheme, {AppSkin fallback = AppSkin.saoAurora}) {
    final t = (serverTheme ?? '').trim().toLowerCase();
    if (t.isEmpty) return fallback;
    if (t.contains('sao')) return AppSkin.saoAurora;
    if (t.contains('purcarte') || t.contains('carte') || t.contains('glass') || t.contains('sky')) {
      return AppSkin.purCarte;
    }
    if (t.contains('cyber') || t.contains('neon') || t.contains('terminal') || t.contains('hacker') || t.contains('matrix')) {
      return AppSkin.cyberNeon;
    }
    if (t.contains('sakura') || t.contains('rose') || t.contains('pink') || t.contains('anime') || t.contains('warm')) {
      return AppSkin.sakuraRose;
    }
    if (t.contains('emerald') || t.contains('mint') || t.contains('forest')) {
      return AppSkin.saoEmerald;
    }
    if (t == 'default' || t == 'komari' || t == 'official' || t.contains('minimal')) {
      return AppSkin.official;
    }
    return fallback;
  }
}

/// Complete semantic palette + geometry tokens for a single skin & brightness.
@immutable
class SaoPalette extends ThemeExtension<SaoPalette> {
  const SaoPalette({
    required this.skin,
    required this.canvas,
    required this.sectionShell,
    required this.sectionBorder,
    required this.card,
    required this.cardNested,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.brand,
    required this.brandBright,
    required this.brandSoft,
    required this.brandSoftBorder,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.rackEmpty,
    required this.heatmapSteps,
    required this.cardShadow,
    required this.pingPalette,
    required this.cardRadius,
    required this.sectionRadius,
    required this.nestedRadius,
    required this.borderWidth,
    required this.glowDots,
  });

  final AppSkin skin;
  final Color canvas;

  /// Outer rounded section container behind KPI & Server cards (signature SAO panel).
  final Color sectionShell;
  final Color sectionBorder;

  final Color card;
  final Color cardNested;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Strong accent for text/icons/badges (e.g. `#45A01E` in SAO Aurora).
  final Color brand;

  /// Vibrant accent for active bars, sparklines, and medium heatmap tiles (`#82DD2D`).
  final Color brandBright;

  /// Soft pill & HUD icon-box fill (`#E9F8DA`).
  final Color brandSoft;

  /// Soft pill & HUD icon-box hairline border (`#BCE897`).
  final Color brandSoftBorder;

  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color rackEmpty;

  /// 4-step heatmap color ramp: [idle, low, medium, high].
  final List<Color> heatmapSteps;

  final Color cardShadow;
  final List<Color> pingPalette;
  final double cardRadius;
  final double sectionRadius;
  final double nestedRadius;
  final double borderWidth;
  final bool glowDots;

  /// True when the skin's accent sits in the same hue family as [danger]
  /// (e.g. Sakura's rose brand vs. its red danger), so brand-coloured
  /// "healthy" signals would read as alarms.
  bool get brandClashesWithDanger {
    final b = HSVColor.fromColor(brand);
    final d = HSVColor.fromColor(danger);
    if (b.saturation < 0.3 || d.saturation < 0.3) return false;
    final diff = (b.hue - d.hue).abs();
    return math.min(diff, 360 - diff) < 30;
  }

  /// Online / healthy indicator colour — always distinguishable from [danger].
  Color get statusOk => brandClashesWithDanger ? success : brandBright;

  /// Normal-range fill for usage meters (below the warning threshold).
  Color get meterOk => brandClashesWithDanger ? success : brand;

  /// Lighter gradient start for [meterOk].
  Color get meterOkBright => brandClashesWithDanger
      ? Color.lerp(success, Colors.white, 0.3)!
      : brandBright;

  Color pingColorFor(String name, int fallbackIndex) {
    final lower = name.toLowerCase();
    if (lower.contains('移动') || lower.contains('cmcc') || lower.contains('mobile')) {
      return lower.contains('v6') ? const Color(0xFFA855F7) : const Color(0xFFEC4899);
    }
    if (lower.contains('联通') || lower.contains('cucc') || lower.contains('unicom')) {
      return const Color(0xFF84CC16);
    }
    if (lower.contains('电信') || lower.contains('ctcc') || lower.contains('telecom')) {
      return const Color(0xFF38BDF8);
    }
    return pingPalette[fallbackIndex.abs() % pingPalette.length];
  }

  /// Resolves the exact palette for any [AppSkin] and [Brightness].
  static SaoPalette of(AppSkin skin, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (skin) {
      AppSkin.saoAurora => isDark ? _saoAuroraDark : _saoAuroraLight,
      AppSkin.saoEmerald => isDark ? _saoEmeraldDark : _saoEmeraldLight,
      AppSkin.purCarte => isDark ? _purCarteDark : _purCarteLight,
      AppSkin.official => isDark ? _officialDark : _officialLight,
      AppSkin.cyberNeon => isDark ? _cyberNeonDark : _cyberNeonLight,
      AppSkin.sakuraRose => isDark ? _sakuraRoseDark : _sakuraRoseLight,
    };
  }

  // Backward-compatible default getters.
  static const light = _saoAuroraLight;
  static const dark = _saoAuroraDark;

  static const _defaultPingLight = [
    Color(0xFFEC4899),
    Color(0xFF84CC16),
    Color(0xFF38BDF8),
    Color(0xFF8B5CF6),
    Color(0xFFF97316),
    Color(0xFF14B8A6),
  ];

  static const _defaultPingDark = [
    Color(0xFFF472B6),
    Color(0xFFA3E635),
    Color(0xFF38BDF8),
    Color(0xFFA78BFA),
    Color(0xFFFB923C),
    Color(0xFF2DD4BF),
  ];

  // 1. SAO Aurora — Exact match to WAOR/Komari-Theme-SAO v2.5.2 (`data-palette="aurora"`)
  static const _saoAuroraLight = SaoPalette(
    skin: AppSkin.saoAurora,
    canvas: Color(0xFFF6F7F9),
    sectionShell: Color(0xFFECEFF3),
    sectionBorder: Color(0xFFDFE4EB),
    card: Color(0xFFFFFFFF),
    cardNested: Color(0xFFF3F5F7),
    border: Color(0xFFE6E9EE),
    borderSubtle: Color(0xFFEEF1F4),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF4B5563),
    textMuted: Color(0xFF7B8494),
    brand: Color(0xFF3E9B1B),
    brandBright: Color(0xFF84DC2F),
    brandSoft: Color(0xFFE9F8DA),
    brandSoftBorder: Color(0xFFBBE694),
    success: Color(0xFF3E9B1B),
    successSoft: Color(0xFFE9F8DA),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFFFEE2E2),
    info: Color(0xFF0EA5E9),
    infoSoft: Color(0xFFE0F2FE),
    rackEmpty: Color(0xFFE5EBDF),
    heatmapSteps: [
      Color(0xFFE5F2D9),
      Color(0xFFBDE98E),
      Color(0xFF82DD2D),
      Color(0xFF43981A),
    ],
    cardShadow: Color(0x0D0F172A),
    pingPalette: _defaultPingLight,
    cardRadius: 16,
    sectionRadius: 22,
    nestedRadius: 12,
    borderWidth: 1.0,
    glowDots: false,
  );

  static const _saoAuroraDark = SaoPalette(
    skin: AppSkin.saoAurora,
    canvas: Color(0xFF0D100E),
    sectionShell: Color(0xFF131815),
    sectionBorder: Color(0xFF222B24),
    card: Color(0xFF181E1A),
    cardNested: Color(0xFF202822),
    border: Color(0xFF29342C),
    borderSubtle: Color(0xFF212A24),
    textPrimary: Color(0xFFF1F5F2),
    textSecondary: Color(0xFFB1BDB4),
    textMuted: Color(0xFF78857C),
    brand: Color(0xFF8AE438),
    brandBright: Color(0xFF6CC922),
    brandSoft: Color(0xFF192D12),
    brandSoftBorder: Color(0xFF2F5621),
    success: Color(0xFF8AE438),
    successSoft: Color(0xFF192D12),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF332710),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF38181A),
    info: Color(0xFF38BDF8),
    infoSoft: Color(0xFF112938),
    rackEmpty: Color(0xFF202A22),
    heatmapSteps: [
      Color(0xFF1E2D1B),
      Color(0xFF2E5A23),
      Color(0xFF53A622),
      Color(0xFF8BE438),
    ],
    cardShadow: Color(0x40000000),
    pingPalette: _defaultPingDark,
    cardRadius: 16,
    sectionRadius: 22,
    nestedRadius: 12,
    borderWidth: 1.0,
    glowDots: true,
  );

  // 2. SAO Emerald
  static const _saoEmeraldLight = SaoPalette(
    skin: AppSkin.saoEmerald,
    canvas: Color(0xFFF4F6F6),
    sectionShell: Color(0xFFEAF0EE),
    sectionBorder: Color(0xFFD8E3DF),
    card: Color(0xFFFFFFFF),
    cardNested: Color(0xFFF2F6F5),
    border: Color(0xFFE1E8E6),
    borderSubtle: Color(0xFFECF1EF),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF7C8B99),
    brand: Color(0xFF059669),
    brandBright: Color(0xFF10B981),
    brandSoft: Color(0xFFE4F8F0),
    brandSoftBorder: Color(0xFFA7E9CF),
    success: Color(0xFF059669),
    successSoft: Color(0xFFE4F8F0),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFFFEE2E2),
    info: Color(0xFF3B82F6),
    infoSoft: Color(0xFFEFF6FF),
    rackEmpty: Color(0xFFDCEAE4),
    heatmapSteps: [
      Color(0xFFDDF5EC),
      Color(0xFF8CE2C3),
      Color(0xFF10B981),
      Color(0xFF047857),
    ],
    cardShadow: Color(0x0A0F172A),
    pingPalette: _defaultPingLight,
    cardRadius: 18,
    sectionRadius: 22,
    nestedRadius: 13,
    borderWidth: 1.0,
    glowDots: false,
  );

  static const _saoEmeraldDark = SaoPalette(
    skin: AppSkin.saoEmerald,
    canvas: Color(0xFF0B1110),
    sectionShell: Color(0xFF111A18),
    sectionBorder: Color(0xFF1E2D2A),
    card: Color(0xFF15201E),
    cardNested: Color(0xFF1C2A27),
    border: Color(0xFF243733),
    borderSubtle: Color(0xFF1D2C29),
    textPrimary: Color(0xFFF1F5F4),
    textSecondary: Color(0xFFAABBB7),
    textMuted: Color(0xFF718581),
    brand: Color(0xFF34D399),
    brandBright: Color(0xFF10B981),
    brandSoft: Color(0xFF0F2D23),
    brandSoftBorder: Color(0xFF1E5744),
    success: Color(0xFF34D399),
    successSoft: Color(0xFF0F2D23),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF33260F),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF371619),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF13253D),
    rackEmpty: Color(0xFF1C2A27),
    heatmapSteps: [
      Color(0xFF153129),
      Color(0xFF15604A),
      Color(0xFF10B981),
      Color(0xFF34D399),
    ],
    cardShadow: Color(0x38000000),
    pingPalette: _defaultPingDark,
    cardRadius: 18,
    sectionRadius: 22,
    nestedRadius: 13,
    borderWidth: 1.0,
    glowDots: false,
  );

  // 3. PurCarte — Soft Sky & Indigo Glass Aesthetic
  static const _purCarteLight = SaoPalette(
    skin: AppSkin.purCarte,
    canvas: Color(0xFFF1F5FB),
    sectionShell: Color(0xFFE5EDF9),
    sectionBorder: Color(0xFFD2DFF3),
    card: Color(0xFFFCFDFF),
    cardNested: Color(0xFFEFF4FC),
    border: Color(0xFFD9E4F4),
    borderSubtle: Color(0xFFE7EEF9),
    textPrimary: Color(0xFF0F1B33),
    textSecondary: Color(0xFF475875),
    textMuted: Color(0xFF7D8FA9),
    brand: Color(0xFF2563EB),
    brandBright: Color(0xFF38BDF8),
    brandSoft: Color(0xFFE4EFFE),
    brandSoftBorder: Color(0xFFB3D0FC),
    success: Color(0xFF16A34A),
    successSoft: Color(0xFFDCFCE7),
    warning: Color(0xFFEA580C),
    warningSoft: Color(0xFFFFEDD5),
    danger: Color(0xFFE11D48),
    dangerSoft: Color(0xFFFFE4E6),
    info: Color(0xFF6366F1),
    infoSoft: Color(0xFFEEF2FF),
    rackEmpty: Color(0xFFDCE6F7),
    heatmapSteps: [
      Color(0xFFDBEAFE),
      Color(0xFF93C5FD),
      Color(0xFF3B82F6),
      Color(0xFF1D4ED8),
    ],
    cardShadow: Color(0x122563EB),
    pingPalette: [
      Color(0xFF6366F1),
      Color(0xFF0EA5E9),
      Color(0xFF10B981),
      Color(0xFFEC4899),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
    ],
    cardRadius: 20,
    sectionRadius: 26,
    nestedRadius: 14,
    borderWidth: 1.0,
    glowDots: false,
  );

  static const _purCarteDark = SaoPalette(
    skin: AppSkin.purCarte,
    canvas: Color(0xFF0B1120),
    sectionShell: Color(0xFF111A2E),
    sectionBorder: Color(0xFF1E2D4D),
    card: Color(0xFF152036),
    cardNested: Color(0xFF1B2945),
    border: Color(0xFF26385C),
    borderSubtle: Color(0xFF1E2D4A),
    textPrimary: Color(0xFFF1F5FF),
    textSecondary: Color(0xFFAEBCE0),
    textMuted: Color(0xFF7384AB),
    brand: Color(0xFF60A5FA),
    brandBright: Color(0xFF38BDF8),
    brandSoft: Color(0xFF14284A),
    brandSoftBorder: Color(0xFF284B85),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF123222),
    warning: Color(0xFFFB923C),
    warningSoft: Color(0xFF382012),
    danger: Color(0xFFFB7185),
    dangerSoft: Color(0xFF3B1520),
    info: Color(0xFF818CF8),
    infoSoft: Color(0xFF1D224A),
    rackEmpty: Color(0xFF1C2944),
    heatmapSteps: [
      Color(0xFF17284A),
      Color(0xFF1E4485),
      Color(0xFF3B82F6),
      Color(0xFF60A5FA),
    ],
    cardShadow: Color(0x45020617),
    pingPalette: _defaultPingDark,
    cardRadius: 20,
    sectionRadius: 26,
    nestedRadius: 14,
    borderWidth: 1.0,
    glowDots: true,
  );

  // 4. Komari Official Minimal (Zinc / Radix / shadcn crisp aesthetic)
  static const _officialLight = SaoPalette(
    skin: AppSkin.official,
    canvas: Color(0xFFFAFAFA),
    sectionShell: Color(0xFFF4F4F5),
    sectionBorder: Color(0xFFE4E4E7),
    card: Color(0xFFFFFFFF),
    cardNested: Color(0xFFF4F4F5),
    border: Color(0xFFE4E4E7),
    borderSubtle: Color(0xFFECECEF),
    textPrimary: Color(0xFF09090B),
    textSecondary: Color(0xFF3F3F46),
    textMuted: Color(0xFF71717A),
    brand: Color(0xFF18181B),
    brandBright: Color(0xFF3F3F46),
    brandSoft: Color(0xFFECECEF),
    brandSoftBorder: Color(0xFFD4D4D8),
    success: Color(0xFF16A34A),
    successSoft: Color(0xFFDCFCE7),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFEE2E2),
    info: Color(0xFF2563EB),
    infoSoft: Color(0xFFDBEAFE),
    rackEmpty: Color(0xFFE4E4E7),
    heatmapSteps: [
      Color(0xFFE4E4E7),
      Color(0xFFA1A1AA),
      Color(0xFF52525B),
      Color(0xFF18181B),
    ],
    cardShadow: Color(0x06000000),
    pingPalette: _defaultPingLight,
    cardRadius: 11,
    sectionRadius: 14,
    nestedRadius: 8,
    borderWidth: 1.0,
    glowDots: false,
  );

  static const _officialDark = SaoPalette(
    skin: AppSkin.official,
    canvas: Color(0xFF09090B),
    sectionShell: Color(0xFF111114),
    sectionBorder: Color(0xFF27272A),
    card: Color(0xFF141417),
    cardNested: Color(0xFF1C1C21),
    border: Color(0xFF27272A),
    borderSubtle: Color(0xFF1F1F23),
    textPrimary: Color(0xFFFAFAFA),
    textSecondary: Color(0xFFA1A1AA),
    textMuted: Color(0xFF71717A),
    brand: Color(0xFFE4E4E7),
    brandBright: Color(0xFFA1A1AA),
    brandSoft: Color(0xFF232329),
    brandSoftBorder: Color(0xFF3F3F46),
    success: Color(0xFF22C55E),
    successSoft: Color(0xFF0F2B1A),
    warning: Color(0xFFF59E0B),
    warningSoft: Color(0xFF2E220B),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF321414),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF12233B),
    rackEmpty: Color(0xFF222227),
    heatmapSteps: [
      Color(0xFF222227),
      Color(0xFF52525B),
      Color(0xFFA1A1AA),
      Color(0xFFF4F4F5),
    ],
    cardShadow: Color(0x00000000),
    pingPalette: _defaultPingDark,
    cardRadius: 11,
    sectionRadius: 14,
    nestedRadius: 8,
    borderWidth: 1.0,
    glowDots: false,
  );

  // 5. Cyber Neon Terminal
  static const _cyberNeonLight = SaoPalette(
    skin: AppSkin.cyberNeon,
    canvas: Color(0xFFECF4F7),
    sectionShell: Color(0xFFE0ECF1),
    sectionBorder: Color(0xFFC2DBE4),
    card: Color(0xFFF9FCFD),
    cardNested: Color(0xFFEAF3F6),
    border: Color(0xFFC2DBE4),
    borderSubtle: Color(0xFFD9E9EF),
    textPrimary: Color(0xFF0A1F28),
    textSecondary: Color(0xFF2D5160),
    textMuted: Color(0xFF5F8190),
    brand: Color(0xFF0891B2),
    brandBright: Color(0xFF06B6D4),
    brandSoft: Color(0xFFD6F6FB),
    brandSoftBorder: Color(0xFF8BE2F0),
    success: Color(0xFF0D9488),
    successSoft: Color(0xFFCCFBF1),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFE11D48),
    dangerSoft: Color(0xFFFFE4E6),
    info: Color(0xFF7C3AED),
    infoSoft: Color(0xFFEDE9FE),
    rackEmpty: Color(0xFFCDE2E9),
    heatmapSteps: [
      Color(0xFFCFFAFE),
      Color(0xFF67E8F9),
      Color(0xFF06B6D4),
      Color(0xFF0E7490),
    ],
    cardShadow: Color(0x100891B2),
    pingPalette: [
      Color(0xFF06B6D4),
      Color(0xFF8B5CF6),
      Color(0xFF10B981),
      Color(0xFFF43F5E),
      Color(0xFFF59E0B),
      Color(0xFF3B82F6),
    ],
    cardRadius: 10,
    sectionRadius: 13,
    nestedRadius: 7,
    borderWidth: 1.15,
    glowDots: true,
  );

  static const _cyberNeonDark = SaoPalette(
    skin: AppSkin.cyberNeon,
    canvas: Color(0xFF060B10),
    sectionShell: Color(0xFF0B131C),
    sectionBorder: Color(0xFF163246),
    card: Color(0xFF0E1824),
    cardNested: Color(0xFF132232),
    border: Color(0xFF1B3F56),
    borderSubtle: Color(0xFF142C3D),
    textPrimary: Color(0xFFE6FAFF),
    textSecondary: Color(0xFF8EC5D6),
    textMuted: Color(0xFF568396),
    brand: Color(0xFF22D3EE),
    brandBright: Color(0xFF00F0FF),
    brandSoft: Color(0xFF0B2B38),
    brandSoftBorder: Color(0xFF18637B),
    success: Color(0xFF2DD4BF),
    successSoft: Color(0xFF0A2E2B),
    warning: Color(0xFFFACC15),
    warningSoft: Color(0xFF322A0A),
    danger: Color(0xFFFB7185),
    dangerSoft: Color(0xFF3A1220),
    info: Color(0xFFA78BFA),
    infoSoft: Color(0xFF211842),
    rackEmpty: Color(0xFF122534),
    heatmapSteps: [
      Color(0xFF102A3A),
      Color(0xFF105873),
      Color(0xFF06B6D4),
      Color(0xFF22D3EE),
    ],
    cardShadow: Color(0x3300E5FF),
    pingPalette: [
      Color(0xFF22D3EE),
      Color(0xFFA78BFA),
      Color(0xFF2DD4BF),
      Color(0xFFFB7185),
      Color(0xFFFACC15),
      Color(0xFF60A5FA),
    ],
    cardRadius: 10,
    sectionRadius: 13,
    nestedRadius: 7,
    borderWidth: 1.15,
    glowDots: true,
  );

  // 6. Sakura Rose
  static const _sakuraRoseLight = SaoPalette(
    skin: AppSkin.sakuraRose,
    canvas: Color(0xFFFDF8F6),
    sectionShell: Color(0xFFF7ECEA),
    sectionBorder: Color(0xFFEEDAD7),
    card: Color(0xFFFFFFFF),
    cardNested: Color(0xFFFAF2F1),
    border: Color(0xFFF0DFDC),
    borderSubtle: Color(0xFFF6E9E7),
    textPrimary: Color(0xFF2B181B),
    textSecondary: Color(0xFF6E4B51),
    textMuted: Color(0xFF9F7E84),
    brand: Color(0xFFE11D48),
    brandBright: Color(0xFFFB7185),
    brandSoft: Color(0xFFFFE7EC),
    brandSoftBorder: Color(0xFFFDC0CD),
    success: Color(0xFF16A34A),
    successSoft: Color(0xFFDCFCE7),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFBE123C),
    dangerSoft: Color(0xFFFFE4E6),
    info: Color(0xFFEC4899),
    infoSoft: Color(0xFFFCE7F3),
    rackEmpty: Color(0xFFF2DFE2),
    heatmapSteps: [
      Color(0xFFFFE4E8),
      Color(0xFFFDA4AF),
      Color(0xFFFB7185),
      Color(0xFFE11D48),
    ],
    cardShadow: Color(0x10E11D48),
    pingPalette: [
      Color(0xFFE11D48),
      Color(0xFFF59E0B),
      Color(0xFF0EA5E9),
      Color(0xFFA855F7),
      Color(0xFF10B981),
      Color(0xFFEC4899),
    ],
    cardRadius: 20,
    sectionRadius: 24,
    nestedRadius: 14,
    borderWidth: 1.0,
    glowDots: false,
  );

  static const _sakuraRoseDark = SaoPalette(
    skin: AppSkin.sakuraRose,
    canvas: Color(0xFF150E10),
    sectionShell: Color(0xFF1E1417),
    sectionBorder: Color(0xFF362228),
    card: Color(0xFF24181B),
    cardNested: Color(0xFF2D1E22),
    border: Color(0xFF3F2930),
    borderSubtle: Color(0xFF332026),
    textPrimary: Color(0xFFFDF2F4),
    textSecondary: Color(0xFFD6B4BC),
    textMuted: Color(0xFF9A7780),
    brand: Color(0xFFFB7185),
    brandBright: Color(0xFFFDA4AF),
    brandSoft: Color(0xFF3D1721),
    brandSoftBorder: Color(0xFF70283B),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF153020),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF382710),
    danger: Color(0xFFF43F5E),
    dangerSoft: Color(0xFF451420),
    info: Color(0xFFF472B6),
    infoSoft: Color(0xFF3A182D),
    rackEmpty: Color(0xFF322026),
    heatmapSteps: [
      Color(0xFF3B1A23),
      Color(0xFF75283C),
      Color(0xFFE11D48),
      Color(0xFFFB7185),
    ],
    cardShadow: Color(0x40000000),
    pingPalette: _defaultPingDark,
    cardRadius: 20,
    sectionRadius: 24,
    nestedRadius: 14,
    borderWidth: 1.0,
    glowDots: false,
  );

  @override
  SaoPalette copyWith({
    AppSkin? skin,
    Color? canvas,
    Color? sectionShell,
    Color? sectionBorder,
    Color? card,
    Color? cardNested,
    Color? border,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? brand,
    Color? brandBright,
    Color? brandSoft,
    Color? brandSoftBorder,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? rackEmpty,
    List<Color>? heatmapSteps,
    Color? cardShadow,
    List<Color>? pingPalette,
    double? cardRadius,
    double? sectionRadius,
    double? nestedRadius,
    double? borderWidth,
    bool? glowDots,
  }) {
    return SaoPalette(
      skin: skin ?? this.skin,
      canvas: canvas ?? this.canvas,
      sectionShell: sectionShell ?? this.sectionShell,
      sectionBorder: sectionBorder ?? this.sectionBorder,
      card: card ?? this.card,
      cardNested: cardNested ?? this.cardNested,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      brand: brand ?? this.brand,
      brandBright: brandBright ?? this.brandBright,
      brandSoft: brandSoft ?? this.brandSoft,
      brandSoftBorder: brandSoftBorder ?? this.brandSoftBorder,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      rackEmpty: rackEmpty ?? this.rackEmpty,
      heatmapSteps: heatmapSteps ?? this.heatmapSteps,
      cardShadow: cardShadow ?? this.cardShadow,
      pingPalette: pingPalette ?? this.pingPalette,
      cardRadius: cardRadius ?? this.cardRadius,
      sectionRadius: sectionRadius ?? this.sectionRadius,
      nestedRadius: nestedRadius ?? this.nestedRadius,
      borderWidth: borderWidth ?? this.borderWidth,
      glowDots: glowDots ?? this.glowDots,
    );
  }

  @override
  SaoPalette lerp(ThemeExtension<SaoPalette>? other, double t) {
    if (other is! SaoPalette) return this;
    return SaoPalette(
      skin: t < 0.5 ? skin : other.skin,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      sectionShell: Color.lerp(sectionShell, other.sectionShell, t)!,
      sectionBorder: Color.lerp(sectionBorder, other.sectionBorder, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardNested: Color.lerp(cardNested, other.cardNested, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandBright: Color.lerp(brandBright, other.brandBright, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      brandSoftBorder: Color.lerp(brandSoftBorder, other.brandSoftBorder, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      rackEmpty: Color.lerp(rackEmpty, other.rackEmpty, t)!,
      heatmapSteps: [
        for (var i = 0; i < 4; i++)
          Color.lerp(heatmapSteps[i], other.heatmapSteps[i], t)!,
      ],
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      pingPalette: t < 0.5 ? pingPalette : other.pingPalette,
      cardRadius: cardRadius + (other.cardRadius - cardRadius) * t,
      sectionRadius: sectionRadius + (other.sectionRadius - sectionRadius) * t,
      nestedRadius: nestedRadius + (other.nestedRadius - nestedRadius) * t,
      borderWidth: borderWidth + (other.borderWidth - borderWidth) * t,
      glowDots: t < 0.5 ? glowDots : other.glowDots,
    );
  }
}

extension SaoThemeContext on BuildContext {
  SaoPalette get sao =>
      Theme.of(this).extension<SaoPalette>() ?? SaoPalette.light;
}

class SaoTheme {
  SaoTheme._();

  static ThemeData build(AppSkin skin, Brightness brightness) {
    final p = SaoPalette.of(skin, brightness);
    final isDark = brightness == Brightness.dark;
    final onBrand =
        ThemeData.estimateBrightnessForColor(p.brand) == Brightness.dark
            ? Colors.white
            : const Color(0xFF0A140A);

    final scheme = ColorScheme.fromSeed(
      seedColor: p.brand,
      brightness: brightness,
      primary: p.brand,
      onPrimary: onBrand,
      surface: p.card,
      error: p.danger,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.canvas,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(p.cardRadius),
          side: BorderSide(color: p.border, width: p.borderWidth),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardNested,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(p.nestedRadius),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(p.nestedRadius),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(p.nestedRadius),
          borderSide: BorderSide(color: p.brand, width: 1.5),
        ),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 13),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.brand,
          foregroundColor: onBrand,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(p.nestedRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(p.nestedRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.brandSoft,
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.brand : p.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 21,
            color: selected ? p.brand : p.textMuted,
          );
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.brand : p.border,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: p.brandSoft,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(fontSize: 12, color: p.textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? const Color(0xFF263029) : const Color(0xFF1F2937),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData light([AppSkin skin = AppSkin.saoAurora]) =>
      build(skin, Brightness.light);
  static ThemeData dark([AppSkin skin = AppSkin.saoAurora]) =>
      build(skin, Brightness.dark);
}
