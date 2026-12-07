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
      } else if (value is double) {
        saves.add(
          HomeWidget.saveWidgetData<double>(
            entry.key,
            value,
          ).then<void>((_) {}),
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
    final avgRam = online.isEmpty
        ? 0.0
        : online.map((b) => b.ramPct).reduce((a, b) => a + b) / online.length;
    final avgSwap = online.isEmpty
        ? 0.0
        : online
                  .map((b) {
                    final status = b.status;
                    if (status == null || status.swapTotal <= 0) return 0.0;
                    return (status.swap / status.swapTotal * 100)
                        .clamp(0, 100)
                        .toDouble();
                  })
                  .reduce((a, b) => a + b) /
              online.length;
    final avgDisk = online.isEmpty
        ? 0.0
        : online.map((b) => b.diskPct).reduce((a, b) => a + b) / online.length;
    final netUp = online.fold<int>(
      0,
      (acc, b) => acc + (b.status?.netOut ?? 0),
    );
    final netDown = online.fold<int>(
      0,
      (acc, b) => acc + (b.status?.netIn ?? 0),
    );
    final nodesWithStatus = bundles.where((b) => b.status != null).toList();
    final totalUp = nodesWithStatus.fold<int>(
      0,
      (acc, b) => acc + (b.status?.netTotalUp ?? 0),
    );
    final totalDown = nodesWithStatus.fold<int>(
      0,
      (acc, b) => acc + (b.status?.netTotalDown ?? 0),
    );
    final expiringCount = bundles.where((b) {
      final d = b.expiryDays;
      return d != null && d <= settings.expiryWarningDays && d >= -30;
    }).length;
    final clusterPingSamples = <String, List<PingStat>>{};
    final clusterPingNodes = <String, Set<String>>{};
    final clusterPingOrder = <String, int>{};
    for (final bundle in online) {
      for (final ping in bundle.status?.ping.values ?? const <PingStat>[]) {
        clusterPingOrder.putIfAbsent(ping.name, () => clusterPingOrder.length);
        clusterPingSamples.putIfAbsent(ping.name, () => []).add(ping);
        clusterPingNodes.putIfAbsent(ping.name, () => {}).add(bundle.info.uuid);
      }
    }
    final clusterPingNames = clusterPingSamples.keys.toList()
      ..sort((a, b) {
        final countOrder = clusterPingNodes[b]!.length.compareTo(
          clusterPingNodes[a]!.length,
        );
        return countOrder != 0
            ? countOrder
            : clusterPingOrder[a]!.compareTo(clusterPingOrder[b]!);
      });
    final clusterPings = clusterPingNames.take(3).map((name) {
      final samples = clusterPingSamples[name]!;
      final latencies = samples
          .map((sample) => _pingMilliseconds(sample, online: true))
          .where((milliseconds) => milliseconds > 0)
          .toList();
      return <String, Object>{
        'name': name,
        'ms': latencies.isEmpty
            ? -1
            : (latencies.reduce((a, b) => a + b) / latencies.length).round(),
        'loss': _roundPingLoss(
          samples.map((sample) => sample.loss).reduce((a, b) => a + b) /
              samples.length,
        ),
      };
    }).toList();
    final writtenAt = DateTime.now();
    final updatedStr = DateFormat('HH:mm').format(writtenAt);
    final payload = <String, Object>{
      'cluster_title': siteTitle,
      'cluster_online': '$onlineCount / $totalCount 在线',
      'cluster_offline_count': offlineCount.toInt(),
      'cluster_cpu': '${avgCpu.toStringAsFixed(1)}%',
      'cluster_cpu_int': avgCpu.round().clamp(0, 100).toInt(),
      'cluster_online_int': totalCount == 0
          ? 0
          : (onlineCount * 100 ~/ totalCount).clamp(0, 100).toInt(),
      'cluster_ram_int': avgRam.round().clamp(0, 100).toInt(),
      'cluster_swap_int': avgSwap.round().clamp(0, 100).toInt(),
      'cluster_disk_int': avgDisk.round().clamp(0, 100).toInt(),
      'cluster_speed':
          '↑ ${KomariFormatters.formatCompactSpeed(netUp)}  ↓ ${KomariFormatters.formatCompactSpeed(netDown)}',
      'cluster_up_speed': KomariFormatters.formatCompactSpeed(netUp),
      'cluster_down_speed': KomariFormatters.formatCompactSpeed(netDown),
      'cluster_up_total': KomariFormatters.formatBytes(totalUp),
      'cluster_down_total': KomariFormatters.formatBytes(totalDown),
      'cluster_count_text': '$onlineCount / $totalCount',
      'cluster_total_count': totalCount,
      'cluster_time': updatedStr,
      'cluster_ping_json': jsonEncode(clusterPings),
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
        'cluster_online_int': 0,
        'cluster_ram_int': 0,
        'cluster_swap_int': 0,
        'cluster_disk_int': 0,
        'cluster_speed': '--',
        'cluster_up_speed': '--',
        'cluster_down_speed': '--',
        'cluster_up_total': '--',
        'cluster_down_total': '--',
        'cluster_count_text': '0 / 0',
        'cluster_total_count': 0,
        'cluster_time': updatedStr,
        'cluster_ping_json': '[]',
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
        final key = entry.key == 'ping'
            ? 'node_ping_json'
            : 'node_${entry.key}';
        payload[key] = entry.key == 'ping'
            ? jsonEncode(entry.value)
            : entry.value;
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
        'node_swap_int': 0,
        'node_disk_int': 0,
        'node_load1': 0.0,
        'node_load5': 0.0,
        'node_load15': 0.0,
        'node_cores': 0,
        'node_up_speed': '--',
        'node_down_speed': '--',
        'node_up_total': '--',
        'node_down_total': '--',
        'node_uptime_days': 0,
        'node_ping_json': '[]',
        'node_ping_avg_ms': -1,
        'node_ping_avg_loss': 0.0,
        'node_speed': '暂无节点数据',
        'node_updated': updatedStr,
      });
    }

    return payload;
  }

  static Map<String, Object> _nodeFields(NodeBundle bundle) {
    final status = bundle.status;
    final pingStats = status?.ping.values.toList() ?? const <PingStat>[];
    final pingLatencies = pingStats
        .map((ping) => _pingMilliseconds(ping, online: bundle.isOnline))
        .where((milliseconds) => milliseconds > 0)
        .toList();
    final pingAverageMs = pingLatencies.isEmpty
        ? -1
        : (pingLatencies.reduce((a, b) => a + b) / pingLatencies.length)
              .round();
    final pingAverageLoss = pingStats.isEmpty
        ? 0.0
        : _roundPingLoss(
            pingStats.map((ping) => ping.loss).reduce((a, b) => a + b) /
                pingStats.length,
          );
    final cpuPct = bundle.isOnline ? bundle.cpu : 0.0;
    final ramPct = bundle.isOnline ? bundle.ramPct : 0.0;
    final swapPct = bundle.isOnline && status != null && status.swapTotal > 0
        ? (status.swap / status.swapTotal * 100).clamp(0, 100).toDouble()
        : 0.0;
    final diskPct = bundle.isOnline ? bundle.diskPct : 0.0;
    return {
      'uuid': bundle.info.uuid,
      'name': '${bundle.info.flagEmoji} ${bundle.info.name}',
      'status': bundle.isOnline ? '在线' : '离线',
      'online': bundle.isOnline,
      'cpu_text': bundle.isOnline ? '${cpuPct.toStringAsFixed(0)}%' : '--',
      'cpu_int': cpuPct.round().clamp(0, 100).toInt(),
      'ram_text': bundle.isOnline ? '${ramPct.toStringAsFixed(0)}%' : '--',
      'ram_int': ramPct.round().clamp(0, 100).toInt(),
      'swap_int': swapPct.round().clamp(0, 100).toInt(),
      'disk_int': diskPct.round().clamp(0, 100).toInt(),
      'load1': bundle.isOnline ? status?.load1 ?? 0.0 : 0.0,
      'load5': bundle.isOnline ? status?.load5 ?? 0.0 : 0.0,
      'load15': bundle.isOnline ? status?.load15 ?? 0.0 : 0.0,
      'cores': bundle.info.cpuCores > 0 ? bundle.info.cpuCores : 1,
      'up_speed': bundle.isOnline
          ? KomariFormatters.formatCompactSpeed(status?.netOut)
          : '--',
      'down_speed': bundle.isOnline
          ? KomariFormatters.formatCompactSpeed(status?.netIn)
          : '--',
      'up_total': bundle.isOnline
          ? KomariFormatters.formatBytes(status?.netTotalUp)
          : '--',
      'down_total': bundle.isOnline
          ? KomariFormatters.formatBytes(status?.netTotalDown)
          : '--',
      'uptime_days': bundle.isOnline ? (status?.uptime ?? 0) ~/ 86400 : 0,
      'ping': [
        for (final ping in pingStats.take(3))
          {
            'name': ping.name,
            'ms': _pingMilliseconds(ping, online: bundle.isOnline),
            'loss': _roundPingLoss(ping.loss),
          },
      ],
      'ping_avg_ms': pingAverageMs,
      'ping_avg_loss': pingAverageLoss,
      'speed': bundle.isOnline
          ? '↑ ${KomariFormatters.formatCompactSpeed(status?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(status?.netIn)}'
          : '节点当前离线',
    };
  }

  static int _pingMilliseconds(PingStat ping, {required bool online}) {
    final milliseconds = ping.latest >= 0 ? ping.latest : ping.avg;
    return online && milliseconds > 0 ? milliseconds : -1;
  }

  static double _roundPingLoss(double loss) => (loss * 10).roundToDouble() / 10;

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
