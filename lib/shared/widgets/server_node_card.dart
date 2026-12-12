import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';
import '../../core/network/komari_client.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/komari_models.dart';
import 'sao_hud_graphics.dart';
import 'sao_widgets.dart';

const _kTabular = [FontFeature.tabularFigures()];

/// Pixel-refined native server card faithfully matching SAO v2.5.2 `server-card`:
/// - Circular flag + bold node name + today's traffic chart button + OS badge
/// - 2×2 vitals grid (`CPU`, `内存`, `磁盘`, `负载`) with gradient `VitalTrackBar`
/// - Side-by-side `↑ 上行` / `↓ 下行` live rates with dotted activity track + totals
/// - Multi-block segmented traffic quota bar (`SegmentedBlockBar`)
/// - Per-carrier 3-network latency & loss rows (`三网延迟与丢包`) with quality strips
/// - Clean footer: uptime in brand accent + remaining expiry days
class ServerNodeCard extends StatelessWidget {
  const ServerNodeCard({
    super.key,
    required this.bundle,
    this.daily,
    required this.expiryWarningDays,
    required this.onTap,
    required this.onTapTodayTraffic,
  });

  final NodeBundle bundle;
  final NodeDailyTraffic? daily;
  final int expiryWarningDays;
  final VoidCallback onTap;
  final VoidCallback onTapTodayTraffic;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final info = bundle.info;
    final st = bundle.status;
    final online = bundle.isOnline;
    final ramTotal = (st?.ramTotal ?? 0) > 0 ? st!.ramTotal : info.memTotal;
    final diskTotal = (st?.diskTotal ?? 0) > 0 ? st!.diskTotal : info.diskTotal;
    final loadPct = info.cpuCores > 0
        ? (((st?.load1 ?? 0) / info.cpuCores) * 100).clamp(0.0, 100.0)
        : ((st?.load1 ?? 0) * 25).clamp(0.0, 100.0);
    final expDays = bundle.expiryDays;
    final isExpiring = expDays != null && expDays <= expiryWarningDays;
    final pingList = st?.ping.values.toList() ?? const <PingStat>[];

    final remainingTraffic = info.trafficLimit > 0
        ? (info.trafficLimit - bundle.usedTraffic).clamp(0, info.trafficLimit)
        : 0;

    return SaoCard(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Flag + bold name ... today-traffic bar btn + OS icon chip
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.cardNested,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Text(info.flagEmoji, style: const TextStyle(fontSize: 13.5)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        info.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: online ? p.brandBright : p.danger,
                        shape: BoxShape.circle,
                        boxShadow: p.glowDots
                            ? [
                                BoxShadow(
                                  color: (online ? p.brandBright : p.danger)
                                      .withValues(alpha: 0.7),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    if (info.hidden) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.visibility_off_outlined,
                        size: 13,
                        color: p.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              InkWell(
                onTap: onTapTodayTraffic,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.bar_chart_rounded,
                    size: 17,
                    color: p.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              _OsMicroBadge(os: info.os),
            ],
          ),

          const SizedBox(height: 12),

          // 2×2 Vitals Grid (CPU / 内存 / 磁盘 / 负载)
          Row(
            children: [
              Expanded(
                child: _VitalCell(
                  icon: Icons.memory_rounded,
                  label: 'CPU',
                  value: online ? '${bundle.cpu.toStringAsFixed(2)}%' : '离线',
                  sub: info.cpuCores > 0 ? '${info.cpuCores} 核' : info.arch,
                  percent: online ? bundle.cpu : 0,
                  offline: !online,
                  animatedValue: true,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _VitalCell(
                  icon: Icons.developer_board_rounded,
                  label: '内存',
                  value: online ? '${bundle.ramPct.toStringAsFixed(2)}%' : '--',
                  sub: online
                      ? '${KomariFormatters.formatBytes(st?.ram, decimals: 1)} / ${KomariFormatters.formatBytes(ramTotal, decimals: 1)}'
                      : KomariFormatters.formatBytes(ramTotal, decimals: 1),
                  percent: online ? bundle.ramPct : 0,
                  offline: !online,
                  animatedValue: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _VitalCell(
                  icon: Icons.storage_rounded,
                  label: '磁盘',
                  value: online ? '${bundle.diskPct.toStringAsFixed(1)}%' : '--',
                  sub: online
                      ? '${KomariFormatters.formatBytes(st?.disk, decimals: 1)} / ${KomariFormatters.formatBytes(diskTotal, decimals: 1)}'
                      : KomariFormatters.formatBytes(diskTotal, decimals: 1),
                  percent: online ? bundle.diskPct : 0,
                  offline: !online,
                  animatedValue: true,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _VitalCell(
                  icon: Icons.speed_rounded,
                  label: '负载',
                  value: online ? (st?.load1 ?? 0).toStringAsFixed(2) : '--',
                  sub: online
                      ? '${(st?.load5 ?? 0).toStringAsFixed(2)} · ${(st?.load15 ?? 0).toStringAsFixed(2)}'
                      : 'load avg',
                  percent: online ? loadPct : 0,
                  offline: !online,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Network Row: side-by-side ↑ 上行 / ↓ 下行 with dotted activity tracks
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: p.cardNested,
              borderRadius: BorderRadius.circular(p.nestedRadius),
              border: Border.all(color: p.borderSubtle, width: 0.8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _NetDirectionBlock(
                    arrow: '↑',
                    label: '上行',
                    speed: online
                        ? KomariFormatters.formatSpeed(st?.netOut)
                        : '0 B/s',
                    bytesPerSec: online ? (st?.netOut ?? 0) : 0,
                    totalLabel:
                        '出站 ${KomariFormatters.formatBytes(st?.netTotalUp, decimals: 1)}',
                    color: p.brand,
                    live: online,
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: p.border,
                ),
                Expanded(
                  child: _NetDirectionBlock(
                    arrow: '↓',
                    label: '下行',
                    speed: online
                        ? KomariFormatters.formatSpeed(st?.netIn)
                        : '0 B/s',
                    bytesPerSec: online ? (st?.netIn ?? 0) : 0,
                    totalLabel:
                        '入站 ${KomariFormatters.formatBytes(st?.netTotalDown, decimals: 1)}',
                    color: p.info,
                    live: online,
                  ),
                ),
              ],
            ),
          ),

          // Segmented Traffic Quota Bar
          if (info.trafficLimit > 0) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  '剩余流量 ',
                  style: TextStyle(fontSize: 11, color: p.textMuted),
                ),
                Text(
                  KomariFormatters.formatBytes(remainingTraffic, decimals: 1),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                    fontFeatures: _kTabular,
                  ),
                ),
                const Spacer(),
                Text(
                  '${KomariFormatters.formatBytes(bundle.usedTraffic, decimals: 1)} / ${KomariFormatters.formatBytes(info.trafficLimit, decimals: 1)}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: p.textMuted,
                    fontFeatures: _kTabular,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            SegmentedBlockBar(
              percent: bundle.trafficPct,
              segments: 26,
              height: 6.5,
              gap: 2.0,
            ),
          ],

          // 3-Network Latency & Packet Loss rows (`三网延迟与丢包`)
          if (pingList.isNotEmpty) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  '三网延迟与丢包',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: p.textMuted,
                  ),
                ),
                const Spacer(),
                if (daily != null)
                  GestureDetector(
                    onTap: onTapTodayTraffic,
                    child: Text(
                      '今日 ${KomariFormatters.formatBytes(daily!.totalBytes, decimals: 1)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: p.brand,
                        fontWeight: FontWeight.w600,
                        fontFeatures: _kTabular,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < pingList.length; i++) ...[
              _CarrierPingStripRow(
                stat: pingList[i],
                color: p.pingColorFor(pingList[i].name, i),
              ),
              if (i < pingList.length - 1) const SizedBox(height: 5.5),
            ],
          ],

          // Card Footer: Uptime & Expiry
          const SizedBox(height: 11),
          Divider(height: 1, color: p.borderSubtle),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '在线 ',
                style: TextStyle(fontSize: 11, color: p.textMuted),
              ),
              Text(
                online ? KomariFormatters.formatUptime(st?.uptime) : '已离线',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: online ? p.brand : p.danger,
                  fontFeatures: _kTabular,
                ),
              ),
              if (info.group.isNotEmpty) ...[
                Text('  ·  ', style: TextStyle(fontSize: 11, color: p.border)),
                Flexible(
                  child: Text(
                    info.group,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: p.textMuted),
                  ),
                ),
              ] else
                const Spacer(),
              if (info.group.isNotEmpty) const Spacer(),
              Text(
                '到期 ',
                style: TextStyle(fontSize: 11, color: p.textMuted),
              ),
              Text(
                KomariFormatters.formatExpiryLabel(
                  info.expiredAt,
                  autoRenewal: info.autoRenewal,
                ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: expDays != null && expDays < 0
                      ? p.danger
                      : (isExpiring ? p.warning : p.textSecondary),
                  fontFeatures: _kTabular,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VitalCell extends StatelessWidget {
  const _VitalCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.percent,
    required this.offline,
    this.animatedValue = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final double percent;
  final bool offline;
  final bool animatedValue;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final valueStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w800,
      color: offline ? p.danger : p.textPrimary,
      fontFeatures: _kTabular,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: p.textMuted),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: p.textSecondary,
              ),
            ),
            const Spacer(),
            if (animatedValue && value.endsWith('%'))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SaoAnimatedNumber(
                    text: value.substring(0, value.length - 1),
                    style: valueStyle,
                  ),
                  Text('%', style: valueStyle),
                ],
              )
            else
              Text(value, style: valueStyle),
          ],
        ),
        const SizedBox(height: 4.5),
        VitalTrackBar(percent: percent, height: 6.5),
        const SizedBox(height: 3),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9.8,
            color: p.textMuted,
            fontFeatures: _kTabular,
          ),
        ),
      ],
    );
  }
}

class _NetDirectionBlock extends StatelessWidget {
  const _NetDirectionBlock({
    required this.arrow,
    required this.label,
    required this.speed,
    required this.bytesPerSec,
    required this.totalLabel,
    required this.color,
    required this.live,
  });

  final String arrow;
  final String label;
  final String speed;
  final int bytesPerSec;
  final String totalLabel;
  final Color color;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$arrow $label',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: p.textMuted,
              ),
            ),
            const Spacer(),
            if (live) ...[
              Container(
                width: 4.5,
                height: 4.5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 3),
              Text(
                '实时',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          speed,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: live ? color : p.textMuted,
            fontFeatures: _kTabular,
          ),
        ),
        const SizedBox(height: 4),
        DottedActivityTrack(bytesPerSec: bytesPerSec, color: color),
        const SizedBox(height: 3),
        Text(
          totalLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9.8,
            color: p.textMuted,
            fontFeatures: _kTabular,
          ),
        ),
      ],
    );
  }
}

class _CarrierPingStripRow extends StatelessWidget {
  const _CarrierPingStripRow({required this.stat, required this.color});

  final PingStat stat;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final ms = stat.latest >= 0 ? stat.latest : stat.avg;
    final msText = ms > 0 ? '$ms ms' : '--';
    final qualityPct = ms <= 0
        ? 0.0
        : (100.0 - stat.loss).clamp(8.0, 100.0);
    final lossColor = stat.loss >= 20
        ? p.danger
        : (stat.loss >= 5 ? p.warning : p.textMuted);

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                stat.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ),
            Text(
              msText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
                fontFeatures: _kTabular,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 40,
              child: Text(
                '${stat.loss.toStringAsFixed(1)}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: lossColor,
                  fontFeatures: _kTabular,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2.5),
        SegmentedBlockBar(
          percent: qualityPct,
          segments: 28,
          height: 3.2,
          gap: 1.6,
          activeColor: stat.loss >= 25 ? p.danger : color,
          secondaryColor: (stat.loss >= 25 ? p.danger : color).withValues(alpha: 0.6),
          radius: 1.5,
        ),
      ],
    );
  }
}

class _OsMicroBadge extends StatelessWidget {
  const _OsMicroBadge({required this.os});
  final String os;

  @override
  Widget build(BuildContext context) {
    final lower = os.toLowerCase();
    final (Color c, String tag) = lower.contains('ubuntu')
        ? (const Color(0xFFE95420), 'UB')
        : lower.contains('debian')
            ? (const Color(0xFFA80030), 'DB')
            : lower.contains('alpine')
                ? (const Color(0xFF0D597F), 'AL')
                : lower.contains('windows')
                    ? (const Color(0xFF0078D4), 'WN')
                    : lower.contains('centos') || lower.contains('rocky') || lower.contains('alma')
                        ? (const Color(0xFF10B981), 'EL')
                        : lower.contains('arch')
                            ? (const Color(0xFF1793D1), 'AR')
                            : lower.contains('fedora')
                                ? (const Color(0xFF3C6EB4), 'FD')
                                : (context.sao.brand, 'LX');

    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.13),
        shape: BoxShape.circle,
        border: Border.all(color: c.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        tag,
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w900,
          color: c,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// Dense compact server tile for quick scanning across 20+ nodes.
class CompactServerNodeCard extends StatelessWidget {
  const CompactServerNodeCard({
    super.key,
    required this.bundle,
    required this.onTap,
  });

  final NodeBundle bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final online = bundle.isOnline;
    final st = bundle.status;
    return SaoCard(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      radius: (p.cardRadius - 3).clamp(8.0, 18.0),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: online ? p.brandBright : p.danger,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(bundle.info.flagEmoji, style: const TextStyle(fontSize: 17)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bundle.info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  online
                      ? 'CPU ${bundle.cpu.toStringAsFixed(1)}% · RAM ${bundle.ramPct.toStringAsFixed(0)}% · DSK ${bundle.diskPct.toStringAsFixed(0)}%'
                      : '离线',
                  style: TextStyle(
                    fontSize: 11,
                    color: online ? p.textMuted : p.danger,
                    fontFeatures: _kTabular,
                  ),
                ),
              ],
            ),
          ),
          if (online)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '↑ ${KomariFormatters.formatCompactSpeed(st?.netOut)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.brand,
                    fontFeatures: _kTabular,
                  ),
                ),
                Text(
                  '↓ ${KomariFormatters.formatCompactSpeed(st?.netIn)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.info,
                    fontFeatures: _kTabular,
                  ),
                ),
              ],
            ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
        ],
      ),
    );
  }
}

/// Shared modal showing a node's since-midnight traffic & peak speeds.
Future<void> showTodayTrafficModal(
  BuildContext context, {
  required KomariClient? client,
  required NodeBundle bundle,
  NodeDailyTraffic? cachedDaily,
}) {
  final p = context.sao;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => FutureBuilder<NodeDailyTraffic>(
      initialData: cachedDaily,
      future: client == null
          ? Future.value(cachedDaily ?? NodeDailyTraffic.empty)
          : client
              .getTodayTrafficSummary(uuid: bundle.info.uuid)
              .then((m) => m[bundle.info.uuid] ?? cachedDaily ?? NodeDailyTraffic.empty),
      builder: (_, snap) {
        final d = snap.data ?? NodeDailyTraffic.empty;
        String fmtTime(DateTime? t) =>
            t == null ? '' : ' (${DateFormat('HH:mm').format(t.toLocal())})';
        final content = Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(bundle.info.flagEmoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${bundle.info.name} · 今日流量与峰值',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  if (snap.connectionState == ConnectionState.waiting)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SaoCard(
                      nested: true,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('今日上行', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '↑ ${KomariFormatters.formatBytes(d.upBytes)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: p.brand,
                              fontFeatures: _kTabular,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '峰值 ${KomariFormatters.formatSpeed(d.peakUpSpeed)}${fmtTime(d.peakUpAt)}',
                            style: TextStyle(fontSize: 11, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SaoCard(
                      nested: true,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('今日下行', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '↓ ${KomariFormatters.formatBytes(d.downBytes)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: p.info,
                              fontFeatures: _kTabular,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '峰值 ${KomariFormatters.formatSpeed(d.peakDownSpeed)}${fmtTime(d.peakDownAt)}',
                            style: TextStyle(fontSize: 11, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '账期累计：↑ ${KomariFormatters.formatBytes(bundle.status?.netTotalUp)} · ↓ ${KomariFormatters.formatBytes(bundle.status?.netTotalDown)}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: p.textSecondary,
                  fontFeatures: _kTabular,
                ),
              ),
            ],
          ),
        );
        return SafeArea(
          top: false,
          child: SingleChildScrollView(child: content),
        );
      },
    ),
  );
}
