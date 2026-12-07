import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';
import '../../core/utils/node_provider_service.dart';
import '../../data/models/komari_models.dart';
import 'sao_widgets.dart';

/// Displays resolved node provider / ASN / IP-Geo breakdown in a root modal sheet.
Future<void> showNodeProviderSheet(
  BuildContext context, {
  required NodeInfo node,
  required NodeProviderMetadata metadata,
  Future<void> Function()? onRefresh,
}) async {
  final p = context.sao;
  final geo = metadata.geo;
  final provider = metadata.provider;
  final seller = provider?.seller;
  final network = provider?.network;
  final cleanedOrg = geo?.org != null ? cleanProviderOrg(geo!.org!) : '';

  final rows = <(String, String)>[
    if (seller != null) ('商家', seller.name),
    if (seller != null)
      (
        '识别来源',
        seller.matched != null
            ? '${seller.source.label}（${seller.matched}）'
            : seller.source.label,
      ),
    if (network != null)
      (
        '网络 / ISP',
        network.source == ProviderMatchSource.asn && network.matched != null
            ? '${network.name}（${network.source.label}）'
            : network.name,
      ),
    if (metadata.cityOrRegion.isNotEmpty)
      ('城市 / 地区', metadata.cityOrRegion),
    if (geo?.asn != null && geo!.asn!.isNotEmpty) ('ASN', geo.asn!),
    if (cleanedOrg.isNotEmpty) ('原始组织', cleanedOrg),
    if (geo?.queriedIp != null && geo!.queriedIp!.isNotEmpty)
      ('查询 IP', geo.queriedIp!),
    if (geo?.source != null && geo!.source!.isNotEmpty)
      ('数据源', geo.fromCache ? '${geo.source}（本地缓存）' : geo.source!)
    else if (provider != null)
      ('数据源', '离线关键词匹配'),
  ];

  String? hint;
  if (!metadata.geoEnabled) {
    hint = '已在「设置 → 外观与显示」中关闭在线 IP 厂商查询，当前仅使用离线关键词识别。';
  } else if (!metadata.hasPublicIp) {
    hint = '当前会话未获取到完整公网 IP（访客模式或后端已打码），已自动降级为离线名称/备注/标签识别。登录管理员账号后可反查城市与 ASN。';
  } else if (metadata.loading) {
    hint = '正在按顺序查询公开 IP Geo 接口（ip.sb → ipinfo.io → ipwho.is → ipapi.co）…';
  } else if (geo == null) {
    hint = '在线 IP Geo 接口暂未返回结果（可能受网络或限流影响），可点击下方「重新查询」重试。';
  }

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final bottomInset = MediaQuery.paddingOf(ctx).bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottomInset * 0.25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.dns_rounded, size: 18, color: p.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '厂商与网络归属',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    node.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                  ),
                ],
              ),
              if (metadata.displayLine.isNotEmpty) ...[
                const SizedBox(height: 10),
                SaoCard(
                  nested: true,
                  radius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          metadata.displayLine,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (rows.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final (k, v) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            k,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SelectableText(
                            v,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (hint != null) ...[
                const SizedBox(height: 10),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: p.textMuted,
                  ),
                ),
              ],
              if (onRefresh != null &&
                  metadata.geoEnabled &&
                  metadata.hasPublicIp) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onRefresh();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('跳过缓存重新查询'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
