import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../data/models/server_profile.dart';
import '../../shared/widgets/sao_widgets.dart';
import '../sites/site_editor_sheet.dart';

class AdminHubPage extends ConsumerWidget {
  const AdminHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.sao;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final server = ref.watch(activeServerProvider);
    final cluster = ref.watch(clusterProvider);

    if (server == null) {
      return SaoEmptyState(
        icon: Icons.admin_panel_settings_outlined,
        title: '请先添加站点',
        actionLabel: '添加站点',
        onAction: () => showSiteEditorSheet(context),
      );
    }

    if (!cluster.me.isAdmin) {
      return ListView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        children: [
          const SizedBox(height: 24),
          SaoCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 30,
                    color: p.brand,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '管理员运维中心',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '当前以访客身份浏览 ${server.displayTitle}。登录后可管理节点、流量账期校准、Ping 探测任务、批量命令执行、离线通知及审计日志。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => showSiteEditorSheet(
                      context,
                      existing: server,
                      initialAuthMode: AuthMode.password,
                    ),
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: const Text('使用管理员账密 + 2FA 登录'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => showSiteEditorSheet(
                      context,
                      existing: server,
                      initialAuthMode: AuthMode.apiKey,
                    ),
                    icon: const Icon(Icons.key_rounded, size: 18),
                    label: const Text('配置 API Key（推荐 · 长期持久）'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final items = [
      (
        icon: Icons.dns_rounded,
        color: p.brand,
        title: '节点管理',
        subtitle: '新增 / 编辑 / 复制安装脚本 / 删除',
        route: '/admin/nodes',
      ),
      (
        icon: Icons.network_ping_rounded,
        color: const Color(0xFFEC4899),
        title: 'Ping 任务',
        subtitle: 'ICMP / TCP / HTTP 探测线路',
        route: '/admin/ping',
      ),
      (
        icon: Icons.terminal_rounded,
        color: p.info,
        title: '批量命令执行',
        subtitle: '远程下发脚本 · 支持二次 2FA',
        route: '/admin/exec',
      ),
      (
        icon: Icons.notifications_active_outlined,
        color: p.warning,
        title: '离线通知',
        subtitle: '服务端离线告警与宽限期设置',
        route: '/admin/notifications',
      ),
      (
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF8B5CF6),
        title: '审计日志',
        subtitle: '登录 / 告警 / 操作记录检索',
        route: '/admin/logs',
      ),
      (
        icon: Icons.devices_other_rounded,
        color: const Color(0xFF14B8A6),
        title: '会话管理',
        subtitle: '查看与注销已登录设备会话',
        route: '/admin/sessions',
      ),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 28 + bottomInset),
      children: [
        // Identity summary card
        SaoCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.verified_user_outlined, color: p.brand, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          cluster.me.username,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        SaoBadge(
                          label: server.authMode == AuthMode.apiKey
                              ? 'API Key'
                              : (cluster.me.twoFaEnabled ? '2FA 已启' : 'Session'),
                          color: p.brand,
                          fontSize: 10.5,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${server.hostLabel}${cluster.serverVersion?.version.isNotEmpty == true ? ' · Komari v${cluster.serverVersion!.version}' : ''}',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () async {
                  final client = ref.read(activeClientProvider);
                  if (server.authMode == AuthMode.password) {
                    await client?.logout();
                  }
                  await ref.read(serversProvider.notifier).updateServer(
                        server.copyWith(
                          authMode: AuthMode.guest,
                          clearUsername: true,
                        ),
                        clearSecrets: true,
                      );
                  await ref.read(clusterProvider.notifier).refreshAll();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                ),
                child: const Text('切回访客', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width >= 600 ? 3 : 2,
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.32,
          children: [
            for (final item in items)
              SaoCard(
                padding: const EdgeInsets.all(14),
                radius: 17,
                onTap: () => context.push(item.route),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(item.icon, color: item.color, size: 20),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SaoCard(
          nested: true,
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: () => launchUrl(
            Uri.parse('${server.baseUrl}/admin'),
            mode: LaunchMode.externalApplication,
          ),
          child: Row(
            children: [
              Icon(Icons.open_in_browser_rounded, size: 20, color: p.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '在浏览器中打开完整 Web 后台（主题 / 插件 / 备份 / 终端）',
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
            ],
          ),
        ),
      ],
    );
  }
}
