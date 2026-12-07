import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';

// ---------------------------------------------------------------------------
// Offline notifications page
// ---------------------------------------------------------------------------

class AdminOfflineNotificationsPage extends ConsumerStatefulWidget {
  const AdminOfflineNotificationsPage({super.key});

  @override
  ConsumerState<AdminOfflineNotificationsPage> createState() =>
      _AdminOfflineNotificationsPageState();
}

class _AdminOfflineNotificationsPageState
    extends ConsumerState<AdminOfflineNotificationsPage> {
  Map<String, OfflineNotificationRule> _rules = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await client.adminListOfflineNotifications();
      if (!mounted) return;
      setState(() {
        _rules = {for (final r in list) r.client: r};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _toggle(NodeInfo node, bool enable) async {
    final prev = _rules[node.uuid];
    final next = OfflineNotificationRule(
      client: node.uuid,
      enable: enable,
      gracePeriod: prev?.gracePeriod ?? 180,
      lastNotified: prev?.lastNotified,
    );
    setState(() => _rules = {..._rules, node.uuid: next});
    try {
      await ref
          .read(activeClientProvider)
          ?.adminToggleOfflineNotifications([node.uuid], enable: enable);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失败：$e')),
        );
      }
      await _load();
    }
  }

  Future<void> _editGrace(NodeInfo node, OfflineNotificationRule rule) async {
    final ctrl = TextEditingController(text: rule.gracePeriod.toString());
    final sec = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${node.name} · 宽限期'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: '离线宽限期（秒）',
            hintText: '默认 180 秒',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (sec == null || sec <= 0) return;
    try {
      await ref.read(activeClientProvider)?.adminSaveOfflineNotification(
            OfflineNotificationRule(
              client: node.uuid,
              enable: rule.enable,
              gracePeriod: sec,
            ),
          );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final nodes = ref.watch(clusterProvider).nodes;

    return Scaffold(
      appBar: AppBar(
        title: const Text('服务端离线通知'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                await ref.read(activeClientProvider)?.adminTestSendMessage();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已发送测试通知')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('发送失败：$e')),
                  );
                }
              }
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('测试推送'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? SaoEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: '加载失败',
                  subtitle: _error,
                  actionLabel: '重试',
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: nodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final n = nodes[i];
                      final rule = _rules[n.uuid] ??
                          OfflineNotificationRule(client: n.uuid, enable: false);
                      return SaoCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        radius: 14,
                        onTap: () => _editGrace(n, rule),
                        child: Row(
                          children: [
                            Text(n.flagEmoji, style: const TextStyle(fontSize: 19)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '宽限期 ${rule.gracePeriod} 秒（点击修改）',
                                    style: TextStyle(fontSize: 11.5, color: p.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: rule.enable,
                              onChanged: (v) => _toggle(n, v),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Audit logs page
// ---------------------------------------------------------------------------

class AdminLogsPage extends ConsumerStatefulWidget {
  const AdminLogsPage({super.key});

  @override
  ConsumerState<AdminLogsPage> createState() => _AdminLogsPageState();
}

class _AdminLogsPageState extends ConsumerState<AdminLogsPage> {
  final _queryCtrl = TextEditingController();
  String _msgType = '';
  List<AuditLogEntry> _logs = const [];
  int _total = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await client.adminGetLogs(
        limit: 80,
        page: 1,
        msgType: _msgType,
        query: _queryCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _logs = res.logs;
        _total = res.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Scaffold(
      appBar: AppBar(
        title: Text('审计日志 ($_total)'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: p.card,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _queryCtrl,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: '搜索日志内容、IP 或 UUID…',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      onPressed: _load,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 30,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final (val, label) in const [
                        ('', '全部'),
                        ('info', 'Info'),
                        ('warn', 'Warn'),
                        ('error', 'Error'),
                        ('login', 'Login'),
                        ('logout', 'Logout'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(label, style: const TextStyle(fontSize: 11.5)),
                            selected: _msgType == val,
                            onSelected: (_) {
                              setState(() => _msgType = val);
                              _load();
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? SaoEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: '加载日志失败',
                        subtitle: _error,
                        actionLabel: '重试',
                        onAction: _load,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          itemCount: _logs.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final l = _logs[i];
                            final color = switch (l.msgType.toLowerCase()) {
                              'error' => p.danger,
                              'warn' => p.warning,
                              'login' => p.success,
                              'logout' => p.textMuted,
                              _ => p.info,
                            };
                            return SaoCard(
                              padding: const EdgeInsets.all(12),
                              radius: 13,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      SaoBadge(
                                        label: l.msgType.toUpperCase(),
                                        color: color,
                                        fontSize: 10,
                                      ),
                                      const SizedBox(width: 8),
                                      if (l.ip.isNotEmpty)
                                        Text(
                                          l.ip,
                                          style: TextStyle(fontSize: 11, color: p.textMuted),
                                        ),
                                      const Spacer(),
                                      if (l.time != null)
                                        Text(
                                          DateFormat('MM-dd HH:mm:ss').format(l.time!.toLocal()),
                                          style: TextStyle(fontSize: 11, color: p.textMuted),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    l.message,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: p.textPrimary,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sessions page
// ---------------------------------------------------------------------------

class AdminSessionsPage extends ConsumerStatefulWidget {
  const AdminSessionsPage({super.key});

  @override
  ConsumerState<AdminSessionsPage> createState() => _AdminSessionsPageState();
}

class _AdminSessionsPageState extends ConsumerState<AdminSessionsPage> {
  String _current = '';
  List<AdminSession> _sessions = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await client.adminGetSessions();
      if (!mounted) return;
      setState(() {
        _current = res.current;
        _sessions = res.sessions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _revoke(AdminSession s) async {
    try {
      await ref.read(activeClientProvider)?.adminDeleteSession(s.session);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('注销失败：$e')),
        );
      }
    }
  }

  Future<void> _revokeAll() async {
    final p = context.sao;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('注销全部会话'),
        content: const Text('这会让所有通过账密/OAuth 登录的设备下线（API Key 不受影响）。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('全部注销'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(activeClientProvider)?.adminDeleteAllSessions();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('操作失败：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Scaffold(
      appBar: AppBar(
        title: Text('活跃会话 (${_sessions.length})'),
        actions: [
          if (_sessions.isNotEmpty)
            TextButton(
              onPressed: _revokeAll,
              style: TextButton.styleFrom(foregroundColor: p.danger),
              child: const Text('全部注销'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? SaoEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: '加载失败',
                  subtitle: _error,
                  actionLabel: '重试',
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: _sessions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final s = _sessions[i];
                      final isCur = _current.isNotEmpty && s.session == _current;
                      return SaoCard(
                        padding: const EdgeInsets.all(13),
                        radius: 14,
                        borderColor: isCur ? p.brand : null,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        s.latestIp.isNotEmpty ? s.latestIp : s.ip,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      if (s.loginMethod.isNotEmpty)
                                        SaoBadge(
                                          label: s.loginMethod,
                                          color: p.info,
                                          fontSize: 10,
                                        ),
                                      if (isCur) ...[
                                        const SizedBox(width: 6),
                                        SaoBadge(
                                          label: '当前设备',
                                          color: p.brand,
                                          fontSize: 10,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.userAgent.isEmpty ? s.maskedToken : s.userAgent,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11.5, color: p.textMuted),
                                  ),
                                  if (s.latestOnline != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '最近活跃：${DateFormat('yyyy-MM-dd HH:mm').format(s.latestOnline!.toLocal())}',
                                      style: TextStyle(fontSize: 11, color: p.textMuted),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: '注销会话',
                              icon: Icon(Icons.logout_rounded, size: 19, color: p.danger),
                              onPressed: () => _revoke(s),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
