import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../core/network/realtime_controller.dart';
import '../../core/utils/currency_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/komari_models.dart';
import '../../data/models/server_profile.dart';
import '../../shared/widgets/sao_hud_graphics.dart';
import '../../shared/widgets/sao_widgets.dart';
import '../../shared/widgets/server_node_card.dart';
import '../sites/site_editor_sheet.dart';

const _kTabular = [FontFeature.tabularFigures()];

class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({super.key, required this.onJumpToNodesRegion});

  final ValueChanged<String> onJumpToNodesRegion;

  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends ConsumerState<OverviewPage> {
  String _selectedHomeRegion = 'ALL';

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final server = ref.watch(activeServerProvider);
    final cluster = ref.watch(clusterProvider);
    final settings = ref.watch(settingsProvider);
    final fxRates = ref.watch(fxRatesProvider);
    final client = ref.watch(activeClientProvider);

    if (server == null) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
          child: SaoSectionPanel(
            padding: const EdgeInsets.fromLTRB(3, 22, 3, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SaoSectionTag(
                  icon: Icons.radar_rounded,
                  label: '欢迎使用 Komari Monitor',
                ),
                const SizedBox(height: 16),
                Text(
                  '添加你的第一个监控站点',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '输入自建 Komari 服务端的域名或 IP，即可实时查看节点负载、机架热力矩阵、三网延迟与丢包曲线，并支持多站点快速切换。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: p.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    SaoBadge(label: '访客免登', color: p.brand, fontSize: 11),
                    SaoBadge(label: '账密 + 2FA', color: p.info, fontSize: 11),
                    SaoBadge(label: 'API Key 加密', color: p.brand, fontSize: 11),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => showSiteEditorSheet(context),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('添加 Komari 站点'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (cluster.needsAuth && cluster.nodes.isEmpty) {
      return SaoEmptyState(
        icon: Icons.lock_outline_rounded,
        title: '私有站点需要登录',
        subtitle: cluster.errorMessage ?? '该面板未开放访客访问，请使用管理员账号或 API Key 登录。',
        actionLabel: '立即登录',
        onAction: () => showSiteEditorSheet(
          context,
          existing: server,
          initialAuthMode: AuthMode.password,
        ),
      );
    }

    if (cluster.isInitialLoading && cluster.nodes.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 16, 12, 28 + bottomInset),
        children: [
          Text(
            '正在连接 ${server.hostLabel}…',
            style: TextStyle(fontSize: 13, color: p.textMuted),
          ),
          const SizedBox(height: 10),
          const SaoSkeleton(height: 110, radius: 18),
          const SizedBox(height: 9),
          GridView.count(
            crossAxisCount: 2,
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: 1.72,
            children: [
              for (var i = 0; i < 6; i++)
                const SaoSkeleton(height: 70, radius: 16),
            ],
          ),
          const SizedBox(height: 9),
          const SaoSkeleton(height: 200, radius: 18),
        ],
      );
    }

    if (!cluster.isInitialLoading &&
        !cluster.needsAuth &&
        cluster.nodes.isEmpty) {
      return SaoEmptyState(
        icon: Icons.cloud_off_rounded,
        title: cluster.errorMessage != null ? '无法获取监控数据' : '暂无节点数据',
        subtitle: cluster.errorMessage ?? '该站点还没有接入任何节点。',
        actionLabel: '重试',
        onAction: () => ref.read(clusterProvider.notifier).refreshAll(),
      );
    }

    final expiring = cluster.expiringNodes(settings.expiryWarningDays);
    final isAdmin = cluster.me.isAdmin;
    final totalBillingAsset = _computeBillingAsset(
      cluster.nodes,
      settings.displayCurrency,
      fxRates,
    );
    final sym = KomariFormatters.currencySymbol(settings.displayCurrency);
    final regionCounts = cluster.regionCounts;
    if (_selectedHomeRegion != 'ALL' && !regionCounts.containsKey(_selectedHomeRegion)) {
      _selectedHomeRegion = 'ALL';
    }

    final totalSpeed = cluster.totalNetIn + cluster.totalNetOut;
    final bwSplit = _splitValueUnit(KomariFormatters.formatSpeed(totalSpeed));
    final todayTotalBytes = cluster.totalTodayUp + cluster.totalTodayDown;
    final todaySplit = _splitValueUnit(
      KomariFormatters.formatBytes(todayTotalBytes, decimals: 1),
    );
    final bwTag = KomariFormatters.bandwidthRatingLabel(totalSpeed);
    final greeting = KomariFormatters.greetingForHour(DateTime.now().hour);
    final carriers = cluster.carrierLosses;
    final cpuBars = cluster.cpuEqualizerBars;

    // Preview server list directly inside the lower `服务器集群` section panel (matching SAO landing)
    final allBundles = List<NodeBundle>.from(cluster.bundles)
      ..sort((a, b) {
        final w = a.info.weight.compareTo(b.info.weight);
        return w != 0 ? w : a.info.name.toLowerCase().compareTo(b.info.name.toLowerCase());
      });
    final homeNodes = _selectedHomeRegion == 'ALL'
        ? allBundles
        : allBundles.where((b) => b.info.regionCode == _selectedHomeRegion).toList();
    final previewNodes = homeNodes.take(6).toList();

    return RefreshIndicator(
      color: p.brand,
      onRefresh: () async {
        await ref.read(clusterProvider.notifier).refreshAll();
        await HapticFeedback.lightImpact();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 8, 12, 28 + bottomInset),
        children: [
          // =================================================================
          // Section 1: 监控总览 outer soft-tinted rounded panel (SAO signature)
          // =================================================================
          SaoSectionPanel(
            padding: const EdgeInsets.fromLTRB(3, 14, 3, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tag pill + live connection status
                Row(
                  children: [
                    const SaoSectionTag(
                      icon: Icons.auto_awesome_rounded,
                      label: '监控总览',
                    ),
                    const Spacer(),
                    _TransportPill(transport: cluster.transport),
                  ],
                ),
                const SizedBox(height: 12),

                // Two-tone signature greeting: "下午好，" (dark) + "Guest" (skin brand green)
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      height: 1.15,
                      color: p.textPrimary,
                    ),
                    children: [
                      TextSpan(text: '$greeting，'),
                      TextSpan(
                        text: cluster.me.username,
                        style: TextStyle(color: p.brand),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Subtle expiry hint line (matching SAO typography)
                if (expiring.isNotEmpty)
                  GestureDetector(
                    onTap: () => _showExpiringSheet(context, expiring),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            '当前有 ${expiring.length} 台服务器临近到期，请留意续费维护。',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: p.brand,
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    cluster.lastUpdatedAt != null
                        ? '全部节点状态正常 · 更新于 ${DateFormat('HH:mm:ss').format(cluster.lastUpdatedAt!.toLocal())}${cluster.isFromCache ? '（缓存）' : ''}'
                        : '实时监控服务器负载、资源占用与网络状态。',
                    style: TextStyle(fontSize: 12.5, color: p.textMuted),
                  ),

                if (cluster.errorMessage != null && !cluster.needsAuth) ...[
                  const SizedBox(height: 10),
                  SaoCard(
                    radius: 11,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    backgroundColor: p.dangerSoft,
                    borderColor: p.danger.withValues(alpha: 0.35),
                    child: Row(
                      children: [
                        Icon(Icons.wifi_off_rounded, size: 15, color: p.danger),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '${cluster.errorMessage!}${cluster.nodes.isNotEmpty && cluster.lastUpdatedAt != null ? ' · 显示的是 ${DateFormat('HH:mm:ss').format(cluster.lastUpdatedAt!.toLocal())} 的数据' : ''}',
                            style: TextStyle(fontSize: 11.5, color: p.danger),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.read(clusterProvider.notifier).refreshAll(),
                          style: TextButton.styleFrom(
                            foregroundColor: p.danger,
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          child: Text(
                            '重试',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: p.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Responsive layout: desktop/tablet splits KPI grid (left) + Cluster Status (right)
                LayoutBuilder(
                  builder: (ctx, c) {
                    final isWide = c.maxWidth >= 780;
                    final kpiCols = c.maxWidth >= 520 ? 3 : 2;
                    final kpiGrid = GridView.count(
                      crossAxisCount: kpiCols,
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 9,
                      mainAxisSpacing: 9,
                      childAspectRatio: kpiCols == 3 ? 1.62 : 1.72,
                      children: [
                        _HudStatCard(
                          icon: isAdmin
                              ? Icons.monetization_on_outlined
                              : Icons.dns_outlined,
                          label: isAdmin ? '资产总值' : '在线节点',
                          value: isAdmin
                              ? '$sym${totalBillingAsset.toStringAsFixed(0)}'
                              : '${cluster.onlineCount}',
                          unit: isAdmin
                              ? settings.displayCurrency
                              : '/ ${cluster.totalCount}',
                          graphic: isAdmin
                              ? HudAssetArcGauge(
                                  symbol: sym,
                                  fraction: 0.78,
                                )
                              : SaoRingGauge(
                                  percent: cluster.onlineRatio * 100,
                                  size: 38,
                                  stroke: 4,
                                  color: p.brand,
                                ),
                          onTap: isAdmin
                              ? () => _showAssetSheet(
                                context,
                                cluster.nodes,
                                settings.displayCurrency,
                                fxRates,
                              )
                              : () {
                                  ref
                                      .read(nodeFilterProvider.notifier)
                                      .setOnline(OnlineFilter.online);
                                  context.go('/nodes');
                                },
                        ),
                        _HudStatCard(
                          icon: Icons.sensors_rounded,
                          label: '三网丢包',
                          value: cluster.avgPingLoss.toStringAsFixed(1),
                          unit: '%',
                          graphic: HudCarrierBars(
                            ctLoss: carriers.ct,
                            cuLoss: carriers.cu,
                            cmLoss: carriers.cm,
                          ),
                        ),
                        _HudStatCard(
                          icon: Icons.memory_rounded,
                          label: '平均 CPU',
                          value: cluster.avgCpu.toStringAsFixed(1),
                          unit: '%',
                          graphic: HudCpuEqualizer(bars: cpuBars),
                        ),
                        _HudStatCard(
                          icon: Icons.monitor_heart_outlined,
                          label: '实时带宽',
                          value: bwSplit.$1,
                          unit: bwSplit.$2,
                          graphic: HudBandwidthWave(
                            upHistory: cluster.netUpHistory,
                            downHistory: cluster.netDownHistory,
                          ),
                        ),
                        _HudStatCard(
                          icon: Icons.trending_up_rounded,
                          label: '今日流量',
                          value: cluster.todayTraffic.isEmpty ? '--' : todaySplit.$1,
                          unit: cluster.todayTraffic.isEmpty ? '' : todaySplit.$2,
                          graphic: HudTrafficMiniBars(
                            hasData: cluster.todayTraffic.isNotEmpty,
                          ),
                        ),
                        _HudStatCard(
                          icon: Icons.emoji_events_outlined,
                          label: '稳定评分',
                          value: cluster.stabilityScore.toStringAsFixed(1),
                          unit: '分',
                          graphic: HudRankBadge(score: cluster.stabilityScore),
                          onTap: () => _showLeaderboardSheet(context, cluster.bundles),
                        ),
                      ],
                    );

                    final clusterCard = _ClusterStatusCard(
                      cluster: cluster,
                      bwTag: bwTag,
                      isWide: isWide,
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 12, child: kpiGrid),
                          const SizedBox(width: 12),
                          Expanded(flex: 9, child: clusterCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        kpiGrid,
                        const SizedBox(height: 11),
                        clusterCard,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // =================================================================
          // Section 2: 服务器集群 / 服务器矩阵与实时监控 (matching SAO lower shell)
          // =================================================================
          SaoSectionPanel(
            padding: const EdgeInsets.fromLTRB(3, 14, 3, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SaoSectionTag(
                      icon: Icons.dns_outlined,
                      label: '服务器集群',
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => widget.onJumpToNodesRegion(_selectedHomeRegion),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '全部 ${cluster.totalCount} 台',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.brand,
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 16, color: p.brand),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '服务器矩阵与实时监控',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '实时监控服务器负载、资源占用、网络吞吐与在线状态。',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),

                // White pill region chips with circular count badges (exact SAO look)
                if (regionCounts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _RegionPillChip(
                          flag: '🌐',
                          code: '全部',
                          count: cluster.totalCount,
                          selected: _selectedHomeRegion == 'ALL',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedHomeRegion = 'ALL');
                          },
                        ),
                        const SizedBox(width: 7),
                        for (final entry in regionCounts.entries) ...[
                          _RegionPillChip(
                            flag: KomariFormatters.regionFlagEmoji(entry.key),
                            code: entry.key,
                            count: entry.value,
                            selected: _selectedHomeRegion == entry.key,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () => _selectedHomeRegion =
                                    _selectedHomeRegion == entry.key
                                        ? 'ALL'
                                        : entry.key,
                              );
                            },
                          ),
                          const SizedBox(width: 7),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                if (previewNodes.isEmpty)
                  SaoCard(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        '暂无服务器节点',
                        style: TextStyle(fontSize: 13, color: p.textMuted),
                      ),
                    ),
                  )
                else ...[
                  for (var i = 0; i < previewNodes.length; i++) ...[
                    settings.compactCards
                        ? CompactServerNodeCard(
                            bundle: previewNodes[i],
                            onTap: () => context.push('/node/${previewNodes[i].info.uuid}'),
                          )
                        : ServerNodeCard(
                            bundle: previewNodes[i],
                            daily: cluster.todayTraffic[previewNodes[i].info.uuid],
                            expiryWarningDays: settings.expiryWarningDays,
                            onTap: () => context.push('/node/${previewNodes[i].info.uuid}'),
                            onTapTodayTraffic: () => showTodayTrafficModal(
                              context,
                              client: client,
                              bundle: previewNodes[i],
                              cachedDaily: cluster.todayTraffic[previewNodes[i].info.uuid],
                            ),
                          ),
                    if (i < previewNodes.length - 1) const SizedBox(height: 10),
                  ],
                  if (homeNodes.length > previewNodes.length) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            widget.onJumpToNodesRegion(_selectedHomeRegion),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: p.card,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: Icon(Icons.grid_view_rounded, size: 17, color: p.brand),
                        label: Text(
                          '展开全部 ${homeNodes.length} 台服务器（搜索与排序）',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),
          Center(
            child: Text(
              '${p.skin.shortTag}${cluster.serverVersion?.version.isNotEmpty == true ? ' · Komari v${cluster.serverVersion!.version}' : ''}',
              style: TextStyle(fontSize: 11, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  (String, String) _splitValueUnit(String formatted) {
    final parts = formatted.trim().split(' ');
    if (parts.length >= 2) {
      return (parts.first, parts.sublist(1).join(' '));
    }
    return (formatted, '');
  }

  double _computeBillingAsset(
    List<NodeInfo> nodes,
    String targetCurrency,
    Map<String, double> rates,
  ) {
    double sum = 0;
    for (final n in nodes) {
      if (n.price > 0) {
        sum += CurrencyService.convert(
          n.price,
          fromRaw: n.currency,
          toCode: targetCurrency,
          usdRates: rates,
        );
      }
    }
    return sum;
  }

  void _showExpiringSheet(BuildContext context, List<NodeBundle> expiring) {
    final p = context.sao;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '临近到期服务器（${expiring.length}）',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: expiring.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) {
                  final b = expiring[i];
                  final days = b.expiryDays ?? 0;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(b.info.flagEmoji, style: const TextStyle(fontSize: 22)),
                    title: Text(
                      b.info.name,
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.textPrimary),
                    ),
                    subtitle: Text(
                      b.info.expiredAt != null
                          ? '到期日：${DateFormat('yyyy-MM-dd').format(b.info.expiredAt!.toLocal())}${b.info.autoRenewal ? '（自动续费）' : ''}'
                          : '',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                    trailing: SaoBadge(
                      label: KomariFormatters.formatExpiryLabel(
                        b.info.expiredAt,
                        autoRenewal: b.info.autoRenewal,
                      ),
                      color: days <= 3 ? p.danger : p.warning,
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/node/${b.info.uuid}');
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

  void _showLeaderboardSheet(BuildContext context, List<NodeBundle> bundles) {
    final p = context.sao;
    final scored = bundles.map((b) {
      final score = KomariFormatters.computeStabilityScore(
        onlineRatio: b.isOnline ? 1.0 : 0.0,
        avgLossPercent: b.status?.avgPingLoss ?? 0,
        avgCpuPercent: b.cpu,
      );
      return (bundle: b, score: score);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '节点稳定性评分排行',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '综合在线状态、近 1h 丢包率与 CPU 负载余量计算',
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: scored.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) {
                  final item = scored[i];
                  final b = item.bundle;
                  final color = item.score >= 85
                      ? p.brand
                      : (item.score >= 65 ? p.warning : p.danger);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox(
                      width: 28,
                      child: Text(
                        '#${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: i < 3 ? p.brand : p.textMuted,
                          fontFeatures: _kTabular,
                        ),
                      ),
                    ),
                    title: Text(
                      '${b.info.flagEmoji} ${b.info.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.textPrimary),
                    ),
                    subtitle: Text(
                      b.isOnline
                          ? 'CPU ${b.cpu.toStringAsFixed(1)}% · 丢包 ${(b.status?.avgPingLoss ?? 0).toStringAsFixed(1)}%'
                          : '当前离线',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                    trailing: SaoBadge(
                      label: '${item.score.toStringAsFixed(1)} ${HudRankBadge.rankLabel(item.score)}',
                      color: color,
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/node/${b.info.uuid}');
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

  void _showAssetSheet(
    BuildContext context,
    List<NodeInfo> nodes,
    String targetCurrency,
    Map<String, double> rates,
  ) {
    final p = context.sao;
    final priced = nodes.where((n) => n.price > 0).toList()
      ..sort(
        (a, b) => CurrencyService.convert(
          b.price,
          fromRaw: b.currency,
          toCode: targetCurrency,
          usdRates: rates,
        ).compareTo(
          CurrencyService.convert(
            a.price,
            fromRaw: a.currency,
            toCode: targetCurrency,
            usdRates: rates,
          ),
        ),
      );
    final sym = KomariFormatters.currencySymbol(targetCurrency);

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '服务器账单资产明细（$targetCurrency）',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (priced.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  '暂无已填写价格的节点。可在「管理 → 节点管理」中补充价格与账期。',
                  style: TextStyle(color: p.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: priced.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final n = priced[i];
                    final converted = CurrencyService.convert(
                      n.price,
                      fromRaw: n.currency,
                      toCode: targetCurrency,
                      usdRates: rates,
                    );
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${n.flagEmoji} ${n.name}'),
                      subtitle: Text(
                        '${n.currency}${n.price.toStringAsFixed(2)} / ${n.billingCycle > 0 ? '${n.billingCycle}天' : '周期'}',
                        style: TextStyle(fontSize: 12, color: p.textMuted),
                      ),
                      trailing: Text(
                        '$sym${converted.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          fontFeatures: _kTabular,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Faithful SAO `mao-stat-card`: top tinted HUD icon badge + label, bottom split value/unit & micro-graphic.
class _HudStatCard extends StatelessWidget {
  const _HudStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.graphic,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Widget graphic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return SaoCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              SaoHudIconBox(icon: icon, size: 22),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      KeyedSubtree(
                        key: ValueKey(unit),
                        child: SaoAnimatedNumber(
                          text: value,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                            letterSpacing: -0.5,
                            height: 1.05,
                          ),
                        ),
                      ),
                      if (unit.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 1),
                          child: Text(
                            unit,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              graphic,
            ],
          ),
        ],
      ),
    );
  }
}

/// Faithful SAO `集群状态` card with 4-step sage/lime/emerald rack heatmap grid.
class _ClusterStatusCard extends StatelessWidget {
  const _ClusterStatusCard({
    required this.cluster,
    required this.bwTag,
    required this.isWide,
  });

  final ClusterState cluster;
  final String bwTag;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final onlinePct = cluster.totalCount == 0
        ? '--'
        : (cluster.onlineRatio * 100).toStringAsFixed(0);
    final bundles = cluster.bundles;
    final cols = isWide ? 20 : 14;
    final rows = isWide ? 5 : 5;
    final totalSlots = math.max(cols * rows, ((bundles.length + cols - 1) ~/ cols) * cols);

    return SaoCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.monitor_heart_outlined, size: 16, color: p.textPrimary),
                        const SizedBox(width: 6),
                        Text(
                          '集群状态',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '全节点实时负载与机架全景',
                      style: TextStyle(fontSize: 10.5, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 6,
                children: [
                  SaoBadge(
                    label: cluster.offlineCount == 0 && cluster.totalCount > 0
                        ? '状态健康'
                        : (cluster.totalCount == 0 ? '无节点' : '部分离线'),
                    color: cluster.offlineCount == 0 ? p.brand : p.danger,
                    showDot: true,
                    fontSize: 10,
                    padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                  ),
                  SaoBadge(
                    label: bwTag,
                    color: p.brand,
                    showDot: true,
                    fontSize: 10,
                    padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Inner elevated well
          Container(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
            decoration: BoxDecoration(
              color: p.cardNested.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(p.nestedRadius),
              border: Border.all(color: p.borderSubtle),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SaoAnimatedNumber(
                      text: onlinePct,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                        letterSpacing: -0.6,
                        height: 1.0,
                      ),
                    ),
                    if (cluster.totalCount > 0)
                      Text(
                        '%',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: p.textPrimary,
                          letterSpacing: -0.6,
                          height: 1.0,
                        ),
                      ),
                    const SizedBox(width: 5),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '在线率',
                        style: TextStyle(fontSize: 11, color: p.textMuted),
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '离线服务器',
                          style: TextStyle(fontSize: 10, color: p.textMuted),
                        ),
                        Text(
                          '${cluster.offlineCount} 台',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: cluster.offlineCount > 0 ? p.danger : p.textPrimary,
                            fontFeatures: _kTabular,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Rounded-square rack heatmap grid (`mao-heatmap-cell`)
                GridView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: totalSlots,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.92,
                  ),
                  itemBuilder: (ctx, idx) {
                    if (idx >= bundles.length) {
                      return Container(
                        decoration: BoxDecoration(
                          color: p.heatmapSteps[0].withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(3.5),
                        ),
                      );
                    }
                    final b = bundles[idx];
                    Color tileColor;
                    if (!b.isOnline) {
                      tileColor = p.danger;
                    } else {
                      final speed = (b.status?.netIn ?? 0) + (b.status?.netOut ?? 0);
                      final intensity = math.max(
                        b.cpu / 100.0,
                        speed <= 0
                            ? 0.0
                            : (math.log(speed + 1) / math.log(40 * 1024 * 1024)),
                      );
                      if (intensity >= 0.62) {
                        tileColor = p.heatmapSteps[3];
                      } else if (intensity >= 0.30) {
                        tileColor = p.heatmapSteps[2];
                      } else {
                        tileColor = p.heatmapSteps[1];
                      }
                    }
                    return Tooltip(
                      message:
                          '${b.info.flagEmoji} ${b.info.name}\n${b.isOnline ? 'CPU ${b.cpu.toStringAsFixed(1)}% · RAM ${b.ramPct.toStringAsFixed(0)}%' : '离线'}',
                      child: GestureDetector(
                        onTap: () => context.push('/node/${b.info.uuid}'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: tileColor,
                            borderRadius: BorderRadius.circular(3.5),
                            boxShadow: (b.isOnline && tileColor == p.heatmapSteps[3])
                                ? [
                                    BoxShadow(
                                      color: tileColor.withValues(alpha: 0.35),
                                      blurRadius: 4,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Text(
                      '在线 ${cluster.onlineCount} 台',
                      style: TextStyle(fontSize: 10.5, color: p.textMuted),
                    ),
                    const SizedBox(width: 8),
                    Text('空闲', style: TextStyle(fontSize: 9.5, color: p.textMuted)),
                    const SizedBox(width: 3),
                    for (final step in p.heatmapSteps)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: step,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    const SizedBox(width: 3),
                    Text('高吞吐', style: TextStyle(fontSize: 9.5, color: p.textMuted)),
                    const Spacer(),
                    Text(
                      '共 ${cluster.totalCount} 台 · $totalSlots 槽',
                      style: TextStyle(fontSize: 10, color: p.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Signature SAO white pill region chip with circular count badge (`🇭🇰 HK [7]`).
class _RegionPillChip extends StatelessWidget {
  const _RegionPillChip({
    required this.flag,
    required this.code,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String flag;
  final String code;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.fromLTRB(9, 5, 6, 5),
        decoration: BoxDecoration(
          color: selected ? p.brandSoft : p.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? p.brand : p.border,
            width: selected ? 1.2 : 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(flag, style: const TextStyle(fontSize: 12.5)),
            const SizedBox(width: 5),
            Text(
              code,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? p.brand : p.textPrimary,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: selected
                    ? p.brand.withValues(alpha: 0.16)
                    : p.cardNested,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: selected ? p.brand : p.textMuted,
                  fontFeatures: _kTabular,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransportPill extends StatelessWidget {
  const _TransportPill({required this.transport});
  final ActiveTransport transport;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final (label, color) = switch (transport) {
      ActiveTransport.rpc2WebSocket => ('WS 实时', p.brand),
      ActiveTransport.rpc2Polling => ('RPC2 实时', p.brand),
      ActiveTransport.reconnecting => ('重连中', p.warning),
      ActiveTransport.idle => ('待机', p.textMuted),
    };
    return SaoBadge(label: label, color: color, showDot: true, fontSize: 10.5);
  }
}
