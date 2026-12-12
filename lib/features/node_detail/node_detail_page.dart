import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../background/widget_sync.dart';
import '../../core/utils/cpu_benchmark.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/node_provider_service.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/provider_detail_sheet.dart';
import '../../shared/widgets/sao_hud_graphics.dart';
import '../../shared/widgets/sao_widgets.dart';
import 'metric_charts.dart';

enum _DetailTab { load, ping }

/// Time-window hours (`0` represents high-frequency "实时" recent buffer).
const _loadRanges = [
  (value: 0, label: '实时'),
  (value: 1, label: '1 小时'),
  (value: 4, label: '4 小时'),
  (value: 24, label: '1 天'),
  (value: 168, label: '7 天'),
];

const _pingRanges = [
  (value: 1, label: '1 小时'),
  (value: 4, label: '4 小时'),
  (value: 24, label: '1 天'),
  (value: 168, label: '7 天'),
];

class NodeDetailPage extends ConsumerStatefulWidget {
  const NodeDetailPage({super.key, required this.uuid});

  final String uuid;

  @override
  ConsumerState<NodeDetailPage> createState() => _NodeDetailPageState();
}

class _NodeDetailPageState extends ConsumerState<NodeDetailPage> {
  _DetailTab _tab = _DetailTab.load;
  int _loadHours = 1;
  int _pingHours = 4;
  bool _hardwareExpanded = false;
  bool _smoothSpikes = false;
  bool _connectGaps = false;
  final Set<int> _hiddenPingTaskIds = {};

  bool _loadingLoad = false;
  bool _loadingPing = false;
  bool _loadingToday = false;
  String? _loadError;
  String? _pingError;

  List<LoadRecord> _loadRecords = const [];
  PingRecordsResponse _pingResp = const PingRecordsResponse(
    records: [],
    tasks: [],
  );
  NodeDailyTraffic? _todayTraffic;
  Timer? _liveRecentTimer;
  String? _providerFingerprintKey;
  int _providerSeq = 0;
  NodeProviderMetadata? _providerMeta;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAll);
  }

  @override
  void didUpdateWidget(covariant NodeDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uuid != widget.uuid) {
      _hiddenPingTaskIds.clear();
      _loadRecords = const [];
      _pingResp = const PingRecordsResponse(records: [], tasks: []);
      _todayTraffic = null;
      _providerFingerprintKey = null;
      _providerMeta = null;
      _providerSeq++;
      _loadAll();
    }
  }

  @override
  void dispose() {
    _liveRecentTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    _setupLiveTimer();
    await Future.wait([
      _fetchLoad(),
      _fetchPing(),
      _fetchToday(),
    ]);
  }

  void _setupLiveTimer() {
    _liveRecentTimer?.cancel();
    if (_tab == _DetailTab.load && _loadHours == 0) {
      _liveRecentTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _fetchLoad(silent: true),
      );
    }
  }

  Future<void> _fetchLoad({bool silent = false}) async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    if (!silent) {
      setState(() {
        _loadingLoad = true;
        _loadError = null;
      });
    }
    try {
      final recs = _loadHours == 0
          ? await client.getNodeRecentStatus(widget.uuid)
          : await client.getLoadRecords(
              uuid: widget.uuid,
              hours: _loadHours,
              maxCount: _loadHours >= 168 ? 500 : 360,
            );
      if (!mounted) return;
      setState(() {
        _loadRecords = recs;
        _loadingLoad = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loadingLoad = false;
      });
    }
  }

  Future<void> _fetchPing() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() {
      _loadingPing = true;
      _pingError = null;
    });
    try {
      final resp = await client.getPingRecords(
        uuid: widget.uuid,
        hours: _pingHours,
        maxCount: 2400,
      );
      if (!mounted) return;
      setState(() {
        _pingResp = resp;
        _loadingPing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pingError = e.toString();
        _loadingPing = false;
      });
    }
  }

  Future<void> _fetchToday() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() => _loadingToday = true);
    try {
      final map = await client.getTodayTrafficSummary(uuid: widget.uuid);
      if (!mounted) return;
      setState(() {
        _todayTraffic = map[widget.uuid] ?? _todayTraffic;
        _loadingToday = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingToday = false);
    }
  }

  Future<void> _pinToHomeWidget(NodeInfo info) async {
    final server = ref.read(activeServerProvider);
    if (server == null) return;
    await ref.read(settingsProvider.notifier).update(
          (s) => s.copyWith(
            pinnedWidgetServerId: server.id,
            pinnedWidgetNodeUuid: info.uuid,
            pinnedWidgetNodeName: info.name,
          ),
        );
    await KomariWidgetSync.syncClusterAndNode(
      server: server,
      cluster: ref.read(clusterProvider),
      settings: ref.read(settingsProvider),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已将「${info.name}」设为桌面单节点小组件目标')),
      );
    }
  }

  void _showNodePicker(List<NodeBundle> bundles) {
    final p = context.sao;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.88,
        builder: (_, ctrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Text(
                    '切换服务器（${bundles.length}）',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: ctrl,
                itemCount: bundles.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final b = bundles[i];
                  final selected = b.info.uuid == widget.uuid;
                  return ListTile(
                    leading: Text(b.info.flagEmoji, style: const TextStyle(fontSize: 20)),
                    title: Text(
                      b.info.name,
                      style: TextStyle(
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? p.brand : p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      b.isOnline
                          ? 'CPU ${b.cpu.toStringAsFixed(1)}% · RAM ${b.ramPct.toStringAsFixed(0)}%'
                          : '离线',
                      style: TextStyle(
                        fontSize: 12,
                        color: b.isOnline ? p.textMuted : p.danger,
                      ),
                    ),
                    trailing: selected
                        ? Icon(Icons.check_rounded, color: p.brand)
                        : Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: b.isOnline ? p.success : p.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (!selected) {
                        context.pushReplacement('/node/${b.info.uuid}');
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final cluster = ref.watch(clusterProvider);
    final settings = ref.watch(settingsProvider);
    final bundle = cluster.bundles
        .where((b) => b.info.uuid == widget.uuid)
        .firstOrNull;

    if (bundle == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('节点详情')),
        body: SaoEmptyState(
          icon: Icons.dns_outlined,
          title: '未找到该节点',
          subtitle: '节点可能已被删除，或当前处于其他站点上下文中。',
          actionLabel: '返回',
          onAction: () => context.pop(),
        ),
      );
    }

    final info = bundle.info;
    final st = bundle.status;
    final isPinned = settings.pinnedWidgetNodeUuid == info.uuid;
    final daily = _todayTraffic ?? cluster.todayTraffic[info.uuid];
    final providerMeta = _syncProviderMetadata(
      info,
      allowGeoLookup: settings.enableIpGeoLookup,
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: InkWell(
          onTap: () => _showNodePicker(cluster.bundles),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(info.flagEmoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    info.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: p.textSecondary),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: isPinned ? '已绑定单节点小组件' : '绑定到桌面小组件',
            icon: Icon(
              isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              size: 20,
              color: isPinned ? p.brand : p.textSecondary,
            ),
            onPressed: () => _pinToHomeWidget(info),
          ),
          IconButton(
            tooltip: '刷新图表',
            icon: const Icon(Icons.refresh_rounded, size: 21),
            onPressed: _loadAll,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: p.brand,
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _buildNodeHero(p, bundle, settings.expiryWarningDays),
            const SizedBox(height: 10),
            _buildHardwareAndNetwork(
              context,
              bundle,
              cluster.me.isAdmin,
              daily,
              providerMeta,
              settings.enableIpGeoLookup,
            ),
            const SizedBox(height: 14),

            // Segmented Tab (`负载 | Ping`) + Time range selector
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                SaoSegmentedPill<_DetailTab>(
                  selected: _tab,
                  items: const [
                    (value: _DetailTab.load, label: '负载'),
                    (value: _DetailTab.ping, label: 'Ping'),
                  ],
                  onChanged: (next) {
                    setState(() => _tab = next);
                    _setupLiveTimer();
                  },
                ),
                if (_tab == _DetailTab.load)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SaoSegmentedPill<int>(
                      dense: true,
                      selected: _loadHours,
                      items: _loadRanges,
                      onChanged: (h) {
                        setState(() => _loadHours = h);
                        _setupLiveTimer();
                        _fetchLoad();
                      },
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SaoSegmentedPill<int>(
                      dense: true,
                      selected: _pingHours,
                      items: _pingRanges,
                      onChanged: (h) {
                        setState(() => _pingHours = h);
                        _fetchPing();
                      },
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 14),

            if (_tab == _DetailTab.load)
              _buildLoadSection(p, info, st)
            else
              _buildPingSection(p),
          ],
        ),
      ),
    );
  }

  Widget _buildNodeHero(
    SaoPalette p,
    NodeBundle bundle,
    int expiryWarningDays,
  ) {
    final info = bundle.info;
    final status = bundle.status;
    final subtitle = [
      if (info.os.trim().isNotEmpty) info.os.trim(),
      if (info.arch.trim().isNotEmpty) info.arch.trim(),
      if (info.cpuCores > 0) '${info.cpuCores} 核',
    ].join(' · ');
    final ramTotal = (status?.ramTotal ?? 0) > 0
        ? status!.ramTotal
        : info.memTotal;
    final diskTotal = (status?.diskTotal ?? 0) > 0
        ? status!.diskTotal
        : info.diskTotal;
    final cpuPercent = bundle.isOnline ? bundle.cpu : 0.0;
    final ramPercent = bundle.isOnline ? bundle.ramPct : 0.0;
    final diskPercent = bundle.isOnline ? bundle.diskPct : 0.0;
    final expiryDays = bundle.expiryDays;

    Widget gaugeCenter(double value) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        SaoAnimatedNumber(
          text: value.toStringAsFixed(1),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
            height: 1,
          ),
        ),
        Text(
          '%',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: p.textMuted,
          ),
        ),
      ],
    );

    Widget metric(String label, double value, String caption) => Expanded(
      child: Column(
        children: [
          SaoRingGauge(
            percent: value,
            center: gaugeCenter(value),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: p.textMuted),
          ),
        ],
      ),
    );

    final expired = expiryDays != null && expiryDays < 0;
    final expiring =
        expiryDays != null && expiryDays <= expiryWarningDays && !expired;

    return SaoCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                KomariFormatters.regionFlagEmoji(info.region),
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SaoBadge(
                label: bundle.isOnline ? '在线' : '离线',
                color: bundle.isOnline ? p.success : p.danger,
                showDot: true,
              ),
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(
                '处理器',
                cpuPercent,
                info.cpuCores > 0 ? '${info.cpuCores} 核' : '--',
              ),
              const SizedBox(width: 6),
              metric(
                '内存',
                ramPercent,
                bundle.isOnline
                    ? '${KomariFormatters.formatBytes(status?.ram, decimals: 1)} / ${KomariFormatters.formatBytes(ramTotal, decimals: 1)}'
                    : '离线',
              ),
              const SizedBox(width: 6),
              metric(
                '磁盘',
                diskPercent,
                bundle.isOnline
                    ? '${KomariFormatters.formatBytes(status?.disk, decimals: 1)} / ${KomariFormatters.formatBytes(diskTotal, decimals: 1)}'
                    : '离线',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              SaoBadge(
                label:
                    '↑ ${KomariFormatters.formatCompactSpeed(status?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(status?.netIn)}',
                color: p.textSecondary,
                backgroundColor: p.card,
                borderColor: p.borderSubtle,
                fontSize: 10.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
              ),
              SaoBadge(
                label: '负载 ${(status?.load1 ?? 0).toStringAsFixed(2)}',
                color: p.textSecondary,
                backgroundColor: p.card,
                borderColor: p.borderSubtle,
                fontSize: 10.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
              ),
              SaoBadge(
                label: bundle.isOnline
                    ? '运行 ${KomariFormatters.formatUptime(status?.uptime)}'
                    : '离线',
                color: p.textSecondary,
                backgroundColor: p.card,
                borderColor: p.borderSubtle,
                fontSize: 10.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
              ),
              if (info.expiredAt != null)
                SaoBadge(
                  label: KomariFormatters.formatExpiryLabel(
                    info.expiredAt,
                    autoRenewal: info.autoRenewal,
                  ),
                  color: expired
                      ? p.danger
                      : expiring
                      ? p.warning
                      : p.textSecondary,
                  backgroundColor: expired
                      ? p.danger.withValues(alpha: 0.12)
                      : expiring
                      ? p.warning.withValues(alpha: 0.12)
                      : p.card,
                  borderColor: expired
                      ? p.danger.withValues(alpha: 0.32)
                      : expiring
                      ? p.warning.withValues(alpha: 0.32)
                      : p.borderSubtle,
                  fontSize: 10.5,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _providerFingerprint(NodeInfo info, bool allowGeo) => [
    info.uuid,
    info.name,
    info.region,
    info.tags,
    info.group,
    info.publicRemark,
    info.remark,
    if (allowGeo) info.ipv4,
    if (allowGeo) info.ipv6,
    allowGeo ? '1' : '0',
  ].join('^_');

  NodeProviderMetadata _syncProviderMetadata(
    NodeInfo info, {
    required bool allowGeoLookup,
  }) {
    final fp = _providerFingerprint(info, allowGeoLookup);
    if (_providerFingerprintKey == fp && _providerMeta != null) {
      return _providerMeta!;
    }
    final svc = ref.read(nodeProviderServiceProvider);
    final instant = svc.buildInstantMetadata(
      info,
      allowGeoLookup: allowGeoLookup,
    );
    _providerFingerprintKey = fp;
    _providerMeta = instant;
    if (instant.loading) {
      Future.microtask(
        () => _resolveProvider(
          info,
          allowGeoLookup: allowGeoLookup,
          expectedFp: fp,
        ),
      );
    }
    return instant;
  }

  Future<void> _resolveProvider(
    NodeInfo info, {
    required bool allowGeoLookup,
    required String expectedFp,
    bool forceRefresh = false,
  }) async {
    final seq = ++_providerSeq;
    final svc = ref.read(nodeProviderServiceProvider);
    if (forceRefresh && mounted) {
      setState(() {
        _providerMeta = svc.buildMetadata(
          info,
          geo: _providerMeta?.geo,
          loading: true,
          geoEnabled: allowGeoLookup,
          hasPublicIp: NodeProviderService.publicIpsOf(info).isNotEmpty,
        );
      });
    }
    final resolved = await svc.resolveNode(
      info,
      allowGeoLookup: allowGeoLookup,
      forceRefresh: forceRefresh,
    );
    if (!mounted || seq != _providerSeq || _providerFingerprintKey != expectedFp) {
      return;
    }
    setState(() => _providerMeta = resolved);
  }

  Widget _buildHardwareAndNetwork(
    BuildContext context,
    NodeBundle bundle,
    bool isAdmin,
    NodeDailyTraffic? daily,
    NodeProviderMetadata providerMeta,
    bool allowGeoLookup,
  ) {
    final p = context.sao;
    final info = bundle.info;
    final status = bundle.status;
    final ramTotal = (status?.ramTotal ?? 0) > 0
        ? status!.ramTotal
        : info.memTotal;
    final swapTotal = (status?.swapTotal ?? 0) > 0
        ? status!.swapTotal
        : info.swapTotal;
    final diskTotal = (status?.diskTotal ?? 0) > 0
        ? status!.diskTotal
        : info.diskTotal;

    final systemCard = _InfoPanel(
      title: '系统',
      customRows: {'CPU': _CpuTierBlock(info: info)},
      rowActions: {
        if (providerMeta.hasAnyInfo)
          '厂商': () => showNodeProviderSheet(
            context,
            node: info,
            metadata: providerMeta,
            onRefresh: () => _resolveProvider(
              info,
              allowGeoLookup: allowGeoLookup,
              expectedFp: _providerFingerprint(info, allowGeoLookup),
              forceRefresh: true,
            ),
          ),
      },
      rows: [
        ('状态', bundle.isOnline ? '在线' : '离线'),
        ('CPU', ''),
        ('架构', info.arch.isEmpty ? '-' : info.arch),
        (
          '虚拟化',
          info.virtualization.isEmpty ? '-' : info.virtualization,
        ),
        ('显卡', info.gpuName.isEmpty ? 'None' : info.gpuName),
        ('操作系统', info.os.isEmpty ? '-' : info.os),
        if (info.kernelVersion.isNotEmpty) ('内核', info.kernelVersion),
        if (providerMeta.hasAnyInfo)
          (
            '厂商',
            providerMeta.displayLine.isEmpty ? '-' : providerMeta.displayLine,
          ),
        if (info.ipv4.isNotEmpty) ('IPv4', info.ipv4),
        if (info.publicRemark.isNotEmpty) ('说明', info.publicRemark),
        if (isAdmin && info.remark.isNotEmpty) ('私有备注', info.remark),
      ],
    );
    final resourceCard = _InfoPanel(
      title: '资源',
      rows: [
        (
          '内存',
          '${KomariFormatters.formatBytes(status?.ram)} / ${KomariFormatters.formatBytes(ramTotal)}',
        ),
        (
          'Swap',
          swapTotal > 0
              ? '${KomariFormatters.formatBytes(status?.swap)} / ${KomariFormatters.formatBytes(swapTotal)}'
              : '未启用',
        ),
        (
          '磁盘',
          '${KomariFormatters.formatBytes(status?.disk, decimals: 1)} / ${KomariFormatters.formatBytes(diskTotal, decimals: 1)}',
        ),
        (
          '负载',
          '${(status?.load1 ?? 0).toStringAsFixed(2)} | ${(status?.load5 ?? 0).toStringAsFixed(2)} | ${(status?.load15 ?? 0).toStringAsFixed(2)}',
        ),
        (
          '运行时长',
          bundle.isOnline
              ? KomariFormatters.formatUptime(status?.uptime)
              : '离线',
        ),
        if (info.expiredAt != null)
          (
            '到期时间',
            '${DateFormat('yyyy-MM-dd').format(info.expiredAt!.toLocal())} (${KomariFormatters.formatExpiryLabel(info.expiredAt, autoRenewal: info.autoRenewal)})',
          ),
      ],
    );
    String formatPeakTime(DateTime? time) =>
        time == null ? '' : ' (${DateFormat('HH:mm').format(time.toLocal())})';
    final networkCard = _InfoPanel(
      title: '网络',
      rows: [
        (
          '实时网络',
          '↑ ${KomariFormatters.formatSpeed(status?.netOut)} · ↓ ${KomariFormatters.formatSpeed(status?.netIn)}',
        ),
        (
          '最近更新',
          status?.time != null
              ? DateFormat('HH:mm:ss').format(status!.time!.toLocal())
              : '--',
        ),
        (
          '今日流量',
          daily != null
              ? '↑ ${KomariFormatters.formatBytes(daily.upBytes, decimals: 1)} · ↓ ${KomariFormatters.formatBytes(daily.downBytes, decimals: 1)}'
              : (_loadingToday ? '计算中…' : '--'),
        ),
        (
          '峰值速度',
          daily != null
              ? '↑ ${KomariFormatters.formatCompactSpeed(daily.peakUpSpeed)}${formatPeakTime(daily.peakUpAt)} · ↓ ${KomariFormatters.formatCompactSpeed(daily.peakDownSpeed)}${formatPeakTime(daily.peakDownAt)}'
              : '--',
        ),
      ],
      trailing: IconButton(
        tooltip: '刷新今日流量',
        icon: _loadingToday
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 1.8),
              )
            : Icon(Icons.refresh_rounded, size: 16, color: p.textMuted),
        onPressed: _fetchToday,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Text('总流量', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
          const SizedBox(height: 2),
          Text(
            '↑ ${KomariFormatters.formatBytes(status?.netTotalUp)} · ↓ ${KomariFormatters.formatBytes(status?.netTotalDown)}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          if (info.trafficLimit > 0) ...[
            const SizedBox(height: 6),
            SegmentedBlockBar(
              percent: bundle.trafficPct,
              segments: 24,
              height: 6.5,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${KomariFormatters.formatBytes(bundle.usedTraffic)} / ${KomariFormatters.formatBytes(info.trafficLimit, decimals: 1)}',
                  style: TextStyle(fontSize: 11, color: p.textMuted),
                ),
                const Spacer(),
                Text(
                  '${info.trafficLimitType.toUpperCase()} · ${bundle.trafficPct.toStringAsFixed(1)}%',
                  style: TextStyle(fontSize: 10.5, color: p.textMuted),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          SaoCard(
            padding: const EdgeInsets.all(14),
            radius: 18,
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () =>
                      setState(() => _hardwareExpanded = !_hardwareExpanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '系统与硬件',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _hardwareExpanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            Icons.expand_more_rounded,
                            size: 21,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _hardwareExpanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: constraints.maxWidth >= 720
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: systemCard),
                                    const SizedBox(width: 10),
                                    Expanded(child: resourceCard),
                                  ],
                                )
                              : Column(
                                  children: [
                                    systemCard,
                                    const SizedBox(height: 10),
                                    resourceCard,
                                  ],
                                ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          networkCard,
        ],
      ),
    );
  }

  Widget _buildLoadSection(SaoPalette p, NodeInfo info, NodeStatus? st) {
    if (_loadingLoad && _loadRecords.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null && _loadRecords.isEmpty) {
      return SaoEmptyState(
        icon: Icons.error_outline_rounded,
        title: '负载数据加载失败',
        subtitle: _loadError,
        actionLabel: '重试',
        onAction: _fetchLoad,
      );
    }

    final recs = _loadRecords;
    final isMultiDay = _loadHours >= 24;
    final ramTotal = (st?.ramTotal ?? 0) > 0 ? st!.ramTotal : info.memTotal;
    final diskTotal = (st?.diskTotal ?? 0) > 0 ? st!.diskTotal : info.diskTotal;

    return Column(
      children: [
        LoadChartCard(
          title: 'CPU',
          subtitle: _loadHours == 0 ? '实时高频采样' : '近 $_loadHours 小时',
          currentValue: '${(st?.cpu ?? 0).toStringAsFixed(1)}%',
          fixedMaxY: 100,
          isMultiDay: isMultiDay,
          formatY: (v) => '${v.round()}%',
          series: [
            ChartSeriesData(
              label: 'CPU',
              color: p.brand,
              points: [
                for (final r in recs) (time: r.time, value: r.cpu.clamp(0, 100)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LoadChartCard(
          title: '内存 & Swap',
          currentValue:
              '${KomariFormatters.formatBytes(st?.ram)} / ${KomariFormatters.formatBytes(ramTotal)}',
          fixedMaxY: ramTotal > 0 ? ramTotal.toDouble() : null,
          isMultiDay: isMultiDay,
          formatY: KomariFormatters.formatAxisBytes,
          formatTooltip: (v) => KomariFormatters.formatBytes(v, decimals: 1),
          series: [
            ChartSeriesData(
              label: '内存',
              color: p.info,
              points: [
                for (final r in recs) (time: r.time, value: r.ram.toDouble()),
              ],
            ),
            if (recs.any((r) => r.swap > 0))
              ChartSeriesData(
                label: 'Swap',
                color: const Color(0xFF8B5CF6),
                fill: false,
                points: [
                  for (final r in recs) (time: r.time, value: r.swap.toDouble()),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        LoadChartCard(
          title: '磁盘',
          currentValue:
              '${KomariFormatters.formatBytes(st?.disk, decimals: 1)} / ${KomariFormatters.formatBytes(diskTotal, decimals: 1)}',
          fixedMaxY: diskTotal > 0 ? diskTotal.toDouble() : null,
          isMultiDay: isMultiDay,
          formatY: KomariFormatters.formatAxisBytes,
          formatTooltip: (v) => KomariFormatters.formatBytes(v, decimals: 1),
          series: [
            ChartSeriesData(
              label: '已用磁盘',
              color: p.warning,
              points: [
                for (final r in recs) (time: r.time, value: r.disk.toDouble()),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LoadChartCard(
          title: '网络速率',
          currentValue:
              '↑ ${KomariFormatters.formatCompactSpeed(st?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(st?.netIn)}',
          isMultiDay: isMultiDay,
          formatY: KomariFormatters.formatAxisBytes,
          formatTooltip: (v) => KomariFormatters.formatSpeed(v),
          series: [
            ChartSeriesData(
              label: '上行',
              color: p.brand,
              points: [
                for (final r in recs) (time: r.time, value: r.netOut.toDouble()),
              ],
            ),
            ChartSeriesData(
              label: '下行',
              color: p.info,
              points: [
                for (final r in recs) (time: r.time, value: r.netIn.toDouble()),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LoadChartCard(
          title: '连接数',
          currentValue:
              'TCP ${(st?.connections ?? 0) - (st?.connectionsUdp ?? 0)} · UDP ${st?.connectionsUdp ?? 0}',
          isMultiDay: isMultiDay,
          formatY: (v) => v.round().toString(),
          series: [
            ChartSeriesData(
              label: 'TCP',
              color: const Color(0xFF14B8A6),
              points: [
                for (final r in recs)
                  (time: r.time, value: r.connectionsTcp.toDouble()),
              ],
            ),
            ChartSeriesData(
              label: 'UDP',
              color: const Color(0xFFF97316),
              fill: false,
              points: [
                for (final r in recs)
                  (time: r.time, value: r.connectionsUdp.toDouble()),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LoadChartCard(
          title: '进程数',
          currentValue: '${st?.process ?? 0}',
          isMultiDay: isMultiDay,
          formatY: (v) => v.round().toString(),
          series: [
            ChartSeriesData(
              label: '进程',
              color: const Color(0xFFEC4899),
              points: [
                for (final r in recs)
                  (time: r.time, value: r.process.toDouble()),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPingSection(SaoPalette p) {
    final tasks = _pingResp.tasks;
    final allHidden =
        tasks.isNotEmpty && _hiddenPingTaskIds.length >= tasks.length;

    return SaoCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ping 图表',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '覆盖 $_pingHours 小时 · ${_pingResp.records.length} 条采样',
                    style: TextStyle(fontSize: 11.5, color: p.textMuted),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                tooltip: '刷新 Ping 数据',
                onPressed: _loadingPing ? null : _fetchPing,
                icon: _loadingPing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Controls matching SAO screenshot: 削峰平滑 / 断点连线 / 隐藏全部
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _InlineSwitch(
                label: '削峰平滑',
                value: _smoothSpikes,
                onChanged: (v) => setState(() => _smoothSpikes = v),
              ),
              _InlineSwitch(
                label: '断点连线',
                value: _connectGaps,
                onChanged: (v) => setState(() => _connectGaps = v),
              ),
              if (tasks.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (allHidden) {
                        _hiddenPingTaskIds.clear();
                      } else {
                        _hiddenPingTaskIds
                          ..clear()
                          ..addAll(tasks.map((t) => t.id));
                      }
                    });
                  },
                  icon: Icon(
                    allHidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 15,
                  ),
                  label: Text(
                    allHidden ? '显示全部' : '隐藏全部',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: p.textSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Carrier summary toggle pills (exact SAO style)
          if (tasks.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < tasks.length; i++)
                  Builder(
                    builder: (_) {
                      final t = tasks[i];
                      final color = p.pingColorFor(t.name, i);
                      final hidden = _hiddenPingTaskIds.contains(t.id);
                      final latestVal = t.latest >= 0 ? t.latest : t.avg;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (hidden) {
                              _hiddenPingTaskIds.remove(t.id);
                            } else {
                              _hiddenPingTaskIds.add(t.id);
                            }
                          });
                        },
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 140),
                          opacity: hidden ? 0.42 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: hidden
                                  ? p.cardNested
                                  : color.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: hidden ? p.border : color.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: hidden ? p.textMuted : color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${t.name} ',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  latestVal > 0 ? '${latestVal.toStringAsFixed(1)} ms' : '--',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${t.loss.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: t.loss >= 20
                                        ? p.danger
                                        : (t.loss >= 5 ? p.warning : p.success),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          const SizedBox(height: 14),
          if (_pingError != null && _pingResp.records.isEmpty)
            SaoEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Ping 数据加载失败',
              subtitle: _pingError,
              actionLabel: '重试',
              onAction: _fetchPing,
            )
          else if (_loadingPing && _pingResp.records.isEmpty)
            const SizedBox(
              height: 190,
              child: Center(child: CircularProgressIndicator()),
            )
          else
            PingMultiLineChart(
              tasks: tasks,
              records: _pingResp.records,
              hiddenTaskIds: _hiddenPingTaskIds,
              smoothSpikes: _smoothSpikes,
              connectGaps: _connectGaps,
              isMultiDay: _pingHours >= 24,
            ),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 8),
            for (var i = 0; i < tasks.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: p.pingColorFor(tasks[i].name, i),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tasks[i].name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      'Min ${tasks[i].min} · Avg ${tasks[i].avg} · P99 ${tasks[i].p99} · Max ${tasks[i].max} ms',
                      style: TextStyle(fontSize: 11, color: p.textMuted),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _CpuTierBlock extends StatelessWidget {
  const _CpuTierBlock({required this.info});

  final NodeInfo info;

  Future<void> _openRanking(BuildContext context) async {
    try {
      if (await launchUrl(
        Uri.parse(passMarkCpuLookupUrl(info.cpuName)),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // Some platforms throw instead of returning false when launch fails.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('无法打开 CPU Mark 排行')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final rating = cpuBenchmarkRating(info.cpuName);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (textColor, barColor) = switch (rating.tier) {
      CpuBenchmarkTier.s => (
        isDark ? const Color(0xFFFACC15) : const Color(0xFFCA8A04),
        const Color(0xFFEAB308),
      ),
      CpuBenchmarkTier.a => (
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
        const Color(0xFF3B82F6),
      ),
      CpuBenchmarkTier.b => (
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
        const Color(0xFF22C55E),
      ),
      CpuBenchmarkTier.c => (
        isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
        const Color(0xFFF97316),
      ),
      CpuBenchmarkTier.d => (
        isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
        const Color(0xFFF87171),
      ),
      CpuBenchmarkTier.unknown => (p.textMuted, p.textMuted),
    };
    final cpuName = info.cpuName.isEmpty ? '-' : info.cpuName;
    final cpuValue =
        '$cpuName${info.cpuCores > 0 ? ' (${info.cpuCores} vCPU)' : ''}';
    final tooltip =
        '参考公开天梯与型号代际的本地近似分级${info.cpuCores > 0 ? '，不代表当前 ${info.cpuCores} vCPU 的实测性能' : ''}。${rating.description}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text('CPU', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
              InkWell(
                onTap: () => _openRanking(context),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: p.borderSubtle),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bar_chart_rounded,
                        size: 12,
                        color: p.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'CPU Mark 排行',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 10,
                        color: p.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            cpuValue,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Tooltip(
            triggerMode: TooltipTriggerMode.tap,
            message: tooltip,
            child: Row(
              children: [
                Text(
                  rating.tier.letter,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SaoProgressBar(
                    percent: rating.percent.toDouble(),
                    color: barColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  rating.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.title,
    required this.rows,
    this.trailing,
    this.footer,
    this.customRows = const {},
    this.rowActions = const {},
  });

  final String title;
  final List<(String, String)> rows;
  final Widget? trailing;
  final Widget? footer;
  final Map<String, Widget> customRows;
  final Map<String, VoidCallback> rowActions;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return SaoCard(
      nested: true,
      radius: 14,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          for (final (k, v) in rows)
            customRows[k] ?? _buildRow(p, k, v, rowActions[k]),
          ?footer,
        ],
      ),
    );
  }

  Widget _buildRow(
    SaoPalette p,
    String k,
    String v,
    VoidCallback? onTap,
  ) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 66,
            child: Text(
              k,
              style: TextStyle(fontSize: 11.5, color: p.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
          ),
          if (onTap != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 1),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 15,
                color: p.textMuted,
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: content,
    );
  }
}

class _InlineSwitch extends StatelessWidget {
  const _InlineSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: context.sao.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 4),
        SizedBox(
          height: 26,
          child: FittedBox(
            fit: BoxFit.contain,
            child: Switch(value: value, onChanged: onChanged),
          ),
        ),
      ],
    );
  }
}
