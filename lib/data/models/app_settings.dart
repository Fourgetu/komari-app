import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';

/// User preferences persisted in `SharedPreferences`.
class AppSettings {
  const AppSettings({
    this.skin = AppSkin.saoAurora,
    this.autoMatchServerTheme = true,
    this.themeMode = ThemeMode.system,
    this.refreshSeconds = 3,
    this.compactCards = false,
    this.enableIpGeoLookup = true,
    this.displayCurrency = 'CNY',
    this.expiryWarningDays = 14,
    this.backgroundAlertsEnabled = false,
    this.alertIntervalMinutes = 15,
    this.alertOnOffline = true,
    this.alertOnExpiry = true,
    this.alertCpuThreshold = 90,
    this.alertRamThreshold = 90,
    this.alertTrafficThreshold = 85,
    this.pinnedWidgetServerId,
    this.pinnedWidgetNodeUuid,
    this.pinnedWidgetNodeName,
  });

  /// Manually chosen built-in native skin (also used as fallback when auto-match
  /// encounters an unknown custom server theme).
  final AppSkin skin;

  /// When true, inspects `/api/public` `theme` and automatically switches to
  /// the closest matching built-in native skin.
  final bool autoMatchServerTheme;

  final ThemeMode themeMode;
  final int refreshSeconds;
  final bool compactCards;

  /// When true, looks up public node IPs (visible in admin sessions) against
  /// public HTTPS IP Geo APIs to resolve city, provider organization and ASN.
  final bool enableIpGeoLookup;

  final String displayCurrency;
  final int expiryWarningDays;

  // Background WorkManager alert settings
  final bool backgroundAlertsEnabled;
  final int alertIntervalMinutes;
  final bool alertOnOffline;
  final bool alertOnExpiry;
  final int alertCpuThreshold;
  final int alertRamThreshold;
  final int alertTrafficThreshold;

  // Android home-screen single-node widget binding
  final String? pinnedWidgetServerId;
  final String? pinnedWidgetNodeUuid;
  final String? pinnedWidgetNodeName;

  AppSettings copyWith({
    AppSkin? skin,
    bool? autoMatchServerTheme,
    ThemeMode? themeMode,
    int? refreshSeconds,
    bool? compactCards,
    bool? enableIpGeoLookup,
    String? displayCurrency,
    int? expiryWarningDays,
    bool? backgroundAlertsEnabled,
    int? alertIntervalMinutes,
    bool? alertOnOffline,
    bool? alertOnExpiry,
    int? alertCpuThreshold,
    int? alertRamThreshold,
    int? alertTrafficThreshold,
    String? pinnedWidgetServerId,
    String? pinnedWidgetNodeUuid,
    String? pinnedWidgetNodeName,
  }) {
    return AppSettings(
      skin: skin ?? this.skin,
      autoMatchServerTheme: autoMatchServerTheme ?? this.autoMatchServerTheme,
      themeMode: themeMode ?? this.themeMode,
      refreshSeconds: refreshSeconds ?? this.refreshSeconds,
      compactCards: compactCards ?? this.compactCards,
      enableIpGeoLookup: enableIpGeoLookup ?? this.enableIpGeoLookup,
      displayCurrency: displayCurrency ?? this.displayCurrency,
      expiryWarningDays: expiryWarningDays ?? this.expiryWarningDays,
      backgroundAlertsEnabled:
          backgroundAlertsEnabled ?? this.backgroundAlertsEnabled,
      alertIntervalMinutes: alertIntervalMinutes ?? this.alertIntervalMinutes,
      alertOnOffline: alertOnOffline ?? this.alertOnOffline,
      alertOnExpiry: alertOnExpiry ?? this.alertOnExpiry,
      alertCpuThreshold: alertCpuThreshold ?? this.alertCpuThreshold,
      alertRamThreshold: alertRamThreshold ?? this.alertRamThreshold,
      alertTrafficThreshold:
          alertTrafficThreshold ?? this.alertTrafficThreshold,
      pinnedWidgetServerId: pinnedWidgetServerId ?? this.pinnedWidgetServerId,
      pinnedWidgetNodeUuid: pinnedWidgetNodeUuid ?? this.pinnedWidgetNodeUuid,
      pinnedWidgetNodeName: pinnedWidgetNodeName ?? this.pinnedWidgetNodeName,
    );
  }

  Map<String, dynamic> toJson() => {
    'skin': skin.name,
    'autoMatchServerTheme': autoMatchServerTheme,
    'themeMode': themeMode.name,
    'refreshSeconds': refreshSeconds,
    'compactCards': compactCards,
    'enableIpGeoLookup': enableIpGeoLookup,
    'displayCurrency': displayCurrency,
    'expiryWarningDays': expiryWarningDays,
    'backgroundAlertsEnabled': backgroundAlertsEnabled,
    'alertIntervalMinutes': alertIntervalMinutes,
    'alertOnOffline': alertOnOffline,
    'alertOnExpiry': alertOnExpiry,
    'alertCpuThreshold': alertCpuThreshold,
    'alertRamThreshold': alertRamThreshold,
    'alertTrafficThreshold': alertTrafficThreshold,
    'pinnedWidgetServerId': ?pinnedWidgetServerId,
    'pinnedWidgetNodeUuid': ?pinnedWidgetNodeUuid,
    'pinnedWidgetNodeName': ?pinnedWidgetNodeName,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final mode = switch (json['themeMode']?.toString()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return AppSettings(
      skin: AppSkin.fromString(json['skin']?.toString()),
      autoMatchServerTheme: json['autoMatchServerTheme'] != false,
      themeMode: mode,
      refreshSeconds: (json['refreshSeconds'] as num?)?.toInt().clamp(1, 60) ?? 3,
      compactCards: json['compactCards'] == true,
      enableIpGeoLookup: json['enableIpGeoLookup'] != false,
      displayCurrency: (json['displayCurrency'] ?? 'CNY').toString(),
      expiryWarningDays:
          (json['expiryWarningDays'] as num?)?.toInt().clamp(1, 90) ?? 14,
      backgroundAlertsEnabled: json['backgroundAlertsEnabled'] == true,
      alertIntervalMinutes:
          (json['alertIntervalMinutes'] as num?)?.toInt().clamp(15, 720) ?? 15,
      alertOnOffline: json['alertOnOffline'] != false,
      alertOnExpiry: json['alertOnExpiry'] != false,
      alertCpuThreshold:
          (json['alertCpuThreshold'] as num?)?.toInt().clamp(50, 100) ?? 90,
      alertRamThreshold:
          (json['alertRamThreshold'] as num?)?.toInt().clamp(50, 100) ?? 90,
      alertTrafficThreshold:
          (json['alertTrafficThreshold'] as num?)?.toInt().clamp(50, 100) ?? 85,
      pinnedWidgetServerId: json['pinnedWidgetServerId']?.toString(),
      pinnedWidgetNodeUuid: json['pinnedWidgetNodeUuid']?.toString(),
      pinnedWidgetNodeName: json['pinnedWidgetNodeName']?.toString(),
    );
  }
}
