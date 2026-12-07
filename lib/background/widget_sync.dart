import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
  static const _widgetBridge = MethodChannel(
    'com.komari.komariApp/widget_bridge',
  );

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

    final payload = buildPayload(
      server: server,
      siteTitle: siteTitle,
      nodes: nodes,
      statuses: statuses,
      settings: settings,
    );
    final saves = <Future<void>>[];
    for (final entry in payload.entries) {
      final value = entry.value;
      if (value is String) {
        saves.add(
          HomeWidget.saveWidgetData<String>(
            entry.key,
            value,
          ).then<void>((_) {}),
        );
      } else if (value is int) {
        saves.add(
          HomeWidget.saveWidgetData<int>(entry.key, value).then<void>((_) {}),
        );
      } else if (value is bool) {
        saves.add(
          HomeWidget.saveWidgetData<bool>(entry.key, value).then<void>((_) {}),
        );
      } else {
        throw StateError('Unsupported widget data type: ${value.runtimeType}');
      }
    }
    await Future.wait(saves);

    if (Platform.isIOS) {
      try {
        await _widgetBridge.invokeMethod<void>('writeSnapshot', {
          'json': jsonEncode(payload),
        });
      } catch (error) {
        debugPrint('Widget snapshot write failed: $error');
      }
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

  @visibleForTesting
  static Map<String, Object> buildPayload({
    required ServerProfile server,
    required String siteTitle,
    required List<NodeInfo> nodes,
    required Map<String, NodeStatus> statuses,
    required AppSettings settings,
  }) {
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
    final writtenAt = DateTime.now();
    final updatedStr = DateFormat('HH:mm').format(writtenAt);
    final payload = <String, Object>{
      'cluster_title': siteTitle,
      'cluster_online': '$onlineCount / $totalCount 在线',
      'cluster_offline_count': offlineCount.toInt(),
      'cluster_cpu': '${avgCpu.toStringAsFixed(1)}%',
      'cluster_cpu_int': avgCpu.round().clamp(0, 100).toInt(),
      'cluster_speed':
          '↑ ${KomariFormatters.formatCompactSpeed(netUp)}  ↓ ${KomariFormatters.formatCompactSpeed(netDown)}',
      'cluster_expiry': expiringCount > 0 ? '$expiringCount 台临期' : '状态健康',
      'cluster_updated': '更新 $updatedStr',
      'snapshot_written_at': writtenAt.toIso8601String(),
      'nodes_json': jsonEncode(bundles.map(_nodeFields).toList()),
    };

    if (bundles.isEmpty) {
      payload.addAll({
        'cluster_online': '暂无节点数据',
        'cluster_offline_count': 0,
        'cluster_cpu': '--',
        'cluster_cpu_int': 0,
        'cluster_speed': '--',
        'cluster_expiry': '暂无数据',
      });
    }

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
      for (final entry in _nodeFields(target).entries) {
        payload['node_${entry.key}'] = entry.value;
      }
      payload['node_updated'] = updatedStr;
    } else {
      payload.addAll({
        'node_uuid': '',
        'node_name': '未绑定节点',
        'node_status': '待机',
        'node_online': false,
        'node_cpu_text': '--',
        'node_cpu_int': 0,
        'node_ram_text': '--',
        'node_ram_int': 0,
        'node_speed': '暂无节点数据',
        'node_updated': updatedStr,
      });
    }

    return payload;
  }

  static Map<String, Object> _nodeFields(NodeBundle bundle) {
    final status = bundle.status;
    final cpuPct = bundle.isOnline ? bundle.cpu : 0.0;
    final ramPct = bundle.isOnline ? bundle.ramPct : 0.0;
    return {
      'uuid': bundle.info.uuid,
      'name': '${bundle.info.flagEmoji} ${bundle.info.name}',
      'status': bundle.isOnline ? '在线' : '离线',
      'online': bundle.isOnline,
      'cpu_text': bundle.isOnline ? '${cpuPct.toStringAsFixed(0)}%' : '--',
      'cpu_int': cpuPct.round().clamp(0, 100).toInt(),
      'ram_text': bundle.isOnline ? '${ramPct.toStringAsFixed(0)}%' : '--',
      'ram_int': ramPct.round().clamp(0, 100).toInt(),
      'speed': bundle.isOnline
          ? '↑ ${KomariFormatters.formatCompactSpeed(status?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(status?.netIn)}'
          : '节点当前离线',
    };
  }

  static Future<Map<String, Object?>> diagnose() async {
    if (kIsWeb || !Platform.isIOS) return {'error': 'iOS only'};

    try {
      return await _widgetBridge.invokeMapMethod<String, Object?>('diagnose') ??
          {'error': 'No response from widget bridge'};
    } on PlatformException catch (error) {
      return {'error': error.message ?? error.code};
    } catch (error) {
      return {'error': '$error'};
    }
  }
}
