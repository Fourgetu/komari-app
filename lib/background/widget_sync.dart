import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../app/providers.dart';
import '../core/utils/formatters.dart';
import '../data/models/app_settings.dart';
import '../data/models/komari_models.dart';
import '../data/models/server_profile.dart';

/// Bridges live Komari telemetry into Android AppWidgets and iOS WidgetKit
/// via `home_widget`.
class KomariWidgetSync {
  KomariWidgetSync._();

  static const iosAppGroupId = 'group.com.komari.komariApp';
  static const clusterAndroidName = 'ClusterOverviewWidgetProvider';
  static const nodeAndroidName = 'NodeStatusWidgetProvider';
  static const clusterIosKind = 'ClusterOverviewWidget';
  static const nodeIosKind = 'NodeStatusWidget';

  static bool _iosGroupConfigured = false;

  static bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> ensureInitialized() async {
    if (kIsWeb || !Platform.isIOS || _iosGroupConfigured) return;
    await HomeWidget.setAppGroupId(iosAppGroupId);
    _iosGroupConfigured = true;
  }

  static Future<void> syncClusterAndNode({
    required ServerProfile server,
    required ClusterState cluster,
    required AppSettings settings,
  }) async {
    await syncRaw(
      server: server,
      siteTitle: cluster.publicInfo?.sitename.isNotEmpty == true
          ? cluster.publicInfo!.sitename
          : server.displayTitle,
      nodes: cluster.nodes,
      statuses: cluster.statuses,
      settings: settings,
    );
  }

  static Future<void> syncRaw({
    required ServerProfile server,
    required String siteTitle,
    required List<NodeInfo> nodes,
    required Map<String, NodeStatus> statuses,
    required AppSettings settings,
  }) async {
    if (!_isMobilePlatform) return;
    await ensureInitialized();

    final bundles = [
      for (final n in nodes) NodeBundle(info: n, status: statuses[n.uuid]),
    ];
    final online = bundles.where((b) => b.isOnline).toList();
    final onlineCount = online.length;
    final totalCount = bundles.length;
    final offlineCount = (totalCount - onlineCount).clamp(0, totalCount);
    final avgCpu = online.isEmpty
        ? 0.0
        : online.map((b) => b.cpu).reduce((a, b) => a + b) / online.length;
    final netUp = online.fold<int>(0, (acc, b) => acc + (b.status?.netOut ?? 0));
    final netDown = online.fold<int>(0, (acc, b) => acc + (b.status?.netIn ?? 0));
    final expiringCount = bundles
        .where((b) {
          final d = b.expiryDays;
          return d != null && d <= settings.expiryWarningDays && d >= -30;
        })
        .length;
    final updatedStr = DateFormat('HH:mm').format(DateTime.now());

    // Cluster overview widget keys
    await Future.wait([
      HomeWidget.saveWidgetData<String>('cluster_title', siteTitle),
      HomeWidget.saveWidgetData<String>(
        'cluster_online',
        '$onlineCount / $totalCount 在线',
      ),
      HomeWidget.saveWidgetData<int>('cluster_offline_count', offlineCount),
      HomeWidget.saveWidgetData<String>(
        'cluster_cpu',
        '${avgCpu.toStringAsFixed(1)}%',
      ),
      HomeWidget.saveWidgetData<int>('cluster_cpu_int', avgCpu.round().clamp(0, 100)),
      HomeWidget.saveWidgetData<String>(
        'cluster_speed',
        '↑ ${KomariFormatters.formatCompactSpeed(netUp)}  ↓ ${KomariFormatters.formatCompactSpeed(netDown)}',
      ),
      HomeWidget.saveWidgetData<String>(
        'cluster_expiry',
        expiringCount > 0 ? '$expiringCount 台临期' : '状态健康',
      ),
      HomeWidget.saveWidgetData<String>('cluster_updated', '更新 $updatedStr'),
    ]);

    // Single-node widget keys (use pinned node when matching active server, else first node)
    NodeBundle? target;
    if (settings.pinnedWidgetNodeUuid != null &&
        (settings.pinnedWidgetServerId == null ||
            settings.pinnedWidgetServerId == server.id)) {
      target = bundles
          .where((b) => b.info.uuid == settings.pinnedWidgetNodeUuid)
          .firstOrNull;
    }
    target ??= bundles.isNotEmpty ? bundles.first : null;

    if (target != null) {
      final st = target.status;
      final cpuPct = target.isOnline ? target.cpu : 0.0;
      final ramPct = target.isOnline ? target.ramPct : 0.0;
      await Future.wait([
        HomeWidget.saveWidgetData<String>('node_uuid', target.info.uuid),
        HomeWidget.saveWidgetData<String>(
          'node_name',
          '${target.info.flagEmoji} ${target.info.name}',
        ),
        HomeWidget.saveWidgetData<String>(
          'node_status',
          target.isOnline ? '在线' : '离线',
        ),
        HomeWidget.saveWidgetData<bool>('node_online', target.isOnline),
        HomeWidget.saveWidgetData<String>(
          'node_cpu_text',
          target.isOnline ? '${cpuPct.toStringAsFixed(0)}%' : '--',
        ),
        HomeWidget.saveWidgetData<int>('node_cpu_int', cpuPct.round().clamp(0, 100)),
        HomeWidget.saveWidgetData<String>(
          'node_ram_text',
          target.isOnline ? '${ramPct.toStringAsFixed(0)}%' : '--',
        ),
        HomeWidget.saveWidgetData<int>('node_ram_int', ramPct.round().clamp(0, 100)),
        HomeWidget.saveWidgetData<String>(
          'node_speed',
          target.isOnline
              ? '↑ ${KomariFormatters.formatCompactSpeed(st?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(st?.netIn)}'
              : '节点当前离线',
        ),
        HomeWidget.saveWidgetData<String>('node_updated', updatedStr),
      ]);
    }

    await Future.wait([
      HomeWidget.updateWidget(
        androidName: clusterAndroidName,
        iOSName: clusterIosKind,
      ),
      HomeWidget.updateWidget(
        androidName: nodeAndroidName,
        iOSName: nodeIosKind,
      ),
    ]);
  }
}
