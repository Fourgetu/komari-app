import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';

class AdminNodesPage extends ConsumerStatefulWidget {
  const AdminNodesPage({super.key});

  @override
  ConsumerState<AdminNodesPage> createState() => _AdminNodesPageState();
}

class _AdminNodesPageState extends ConsumerState<AdminNodesPage> {
  List<NodeInfo> _nodes = const [];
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
      final list = await client.adminListClients();
      list.sort((a, b) => a.weight.compareTo(b.weight));
      if (!mounted) return;
      setState(() {
        _nodes = list;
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

  Future<void> _addNode() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新增服务器节点'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '节点名称（可选）',
            hintText: '例如 Tokyo-01',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('创建'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null) return;

    final client = ref.read(activeClientProvider);
    if (client == null) return;
    try {
      final created = await client.adminAddClient(name: name);
      await _load();
      await ref.read(clusterProvider.notifier).refreshNodesMetadata();
      if (mounted) {
        _showInstallCmdDialog(
          name.isEmpty ? created.uuid : name,
          client.buildAgentInstallCommand(created.token),
          created.token,
        );
      }
    } catch (e) {
      _toast('创建失败：$e');
    }
  }

  Future<void> _copyInstallCommand(NodeInfo node) async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    try {
      final token = node.token.isNotEmpty
          ? node.token
          : await client.adminGetClientToken(node.uuid);
      if (token.isEmpty) {
        _toast('未能获取到节点 Token');
        return;
      }
      if (!mounted) return;
      _showInstallCmdDialog(
        node.name,
        client.buildAgentInstallCommand(token),
        token,
      );
    } catch (e) {
      _toast('获取 Token 失败：$e');
    }
  }

  void _showInstallCmdDialog(String name, String cmd, String token) {
    final p = context.sao;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name · 安装命令'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Agent Token', style: TextStyle(fontSize: 12, color: p.textMuted)),
            const SizedBox(height: 4),
            SelectableText(
              token,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            const SizedBox(height: 12),
            Text('Linux 一键安装脚本', style: TextStyle(fontSize: 12, color: p.textMuted)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.cardNested,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                cmd,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: cmd));
              Navigator.pop(ctx);
              _toast('安装命令已复制到剪贴板');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('复制命令'),
          ),
        ],
      ),
    );
  }

  Future<void> _editNode(NodeInfo node) async {
    final nameCtrl = TextEditingController(text: node.name);
    final groupCtrl = TextEditingController(text: node.group);
    final regionCtrl = TextEditingController(text: node.region);
    final tagsCtrl = TextEditingController(text: node.tags);
    final weightCtrl = TextEditingController(text: node.weight.toString());
    final priceCtrl = TextEditingController(
      text: node.price > 0 ? node.price.toString() : '',
    );
    final currencyCtrl = TextEditingController(text: node.currency);
    final cycleCtrl = TextEditingController(
      text: node.billingCycle > 0 ? node.billingCycle.toString() : '30',
    );
    final trafficGbCtrl = TextEditingController(
      text: node.trafficLimit > 0
          ? (node.trafficLimit / (1024 * 1024 * 1024)).toStringAsFixed(0)
          : '',
    );
    final remarkCtrl = TextEditingController(text: node.remark);
    final pubRemarkCtrl = TextEditingController(text: node.publicRemark);

    String limitType = node.trafficLimitType.isEmpty ? 'max' : node.trafficLimitType;
    bool hidden = node.hidden;
    bool autoRenewal = node.autoRenewal;
    DateTime? expiredAt = node.expiredAt;

    final saved = await showModalBottomSheet<bool>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.sao.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '编辑节点 · ${node.name}',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '节点名称'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: regionCtrl,
                        decoration: const InputDecoration(
                          labelText: '地区 (如 🇺🇸 / US)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: groupCtrl,
                        decoration: const InputDecoration(labelText: '分组'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '排序权重'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: tagsCtrl,
                        decoration: const InputDecoration(
                          labelText: '标签 (; 分隔)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: currencyCtrl,
                        decoration: const InputDecoration(labelText: '币种'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '价格'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: cycleCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '周期(天)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: trafficGbCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '流量限额 (GB)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: const ['max', 'sum', 'min', 'up', 'down']
                                .contains(limitType)
                            ? limitType
                            : 'max',
                        decoration: const InputDecoration(labelText: '计算方式'),
                        items: const [
                          DropdownMenuItem(value: 'max', child: Text('双向取大 (max)')),
                          DropdownMenuItem(value: 'sum', child: Text('双向求和 (sum)')),
                          DropdownMenuItem(value: 'up', child: Text('仅上行 (up)')),
                          DropdownMenuItem(value: 'down', child: Text('仅下行 (down)')),
                          DropdownMenuItem(value: 'min', child: Text('双向取小 (min)')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModal(() => limitType = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('到期日期', style: TextStyle(fontSize: 13.5)),
                  subtitle: Text(
                    expiredAt == null
                        ? '未设置（长期）'
                        : DateFormat('yyyy-MM-dd').format(expiredAt!.toLocal()),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (expiredAt != null)
                        IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setModal(() => expiredAt = null),
                        ),
                      OutlinedButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: expiredAt?.toLocal() ??
                                DateTime.now().add(const Duration(days: 30)),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2099),
                          );
                          if (picked != null) {
                            setModal(() => expiredAt = picked.toUtc());
                          }
                        },
                        child: const Text('选择日期'),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('自动续费', style: TextStyle(fontSize: 13.5)),
                  value: autoRenewal,
                  onChanged: (v) => setModal(() => autoRenewal = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('对访客隐藏节点', style: TextStyle(fontSize: 13.5)),
                  value: hidden,
                  onChanged: (v) => setModal(() => hidden = v),
                ),
                TextField(
                  controller: pubRemarkCtrl,
                  decoration: const InputDecoration(labelText: '公开备注'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarkCtrl,
                  decoration: const InputDecoration(labelText: '管理员私有备注'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('保存修改'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true) {
      final client = ref.read(activeClientProvider);
      if (client != null) {
        final gb = double.tryParse(trafficGbCtrl.text.trim()) ?? 0;
        final limitBytes = (gb * 1024 * 1024 * 1024).round();
        try {
          await client.adminEditClient(node.uuid, {
            'name': nameCtrl.text.trim(),
            'region': regionCtrl.text.trim(),
            'group': groupCtrl.text.trim(),
            'tags': tagsCtrl.text.trim(),
            'weight': int.tryParse(weightCtrl.text.trim()) ?? node.weight,
            'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
            'currency': currencyCtrl.text.trim().isEmpty
                ? r'$'
                : currencyCtrl.text.trim(),
            'billing_cycle': int.tryParse(cycleCtrl.text.trim()) ?? 30,
            'auto_renewal': autoRenewal,
            'hidden': hidden,
            'traffic_limit': limitBytes,
            'traffic_limit_type': limitType,
            'expired_at': expiredAt?.toUtc().toIso8601String(),
            'public_remark': pubRemarkCtrl.text.trim(),
            'remark': remarkCtrl.text.trim(),
          });
          _toast('已保存「${nameCtrl.text.trim()}」');
          await _load();
          await ref.read(clusterProvider.notifier).refreshNodesMetadata();
        } catch (e) {
          _toast('保存失败：$e');
        }
      }
    }

    for (final c in [
      nameCtrl,
      groupCtrl,
      regionCtrl,
      tagsCtrl,
      weightCtrl,
      priceCtrl,
      currencyCtrl,
      cycleCtrl,
      trafficGbCtrl,
      remarkCtrl,
      pubRemarkCtrl,
    ]) {
      c.dispose();
    }
  }

  Future<void> _openTrafficSheet(NodeInfo node) async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    AdminClientTraffic traffic;
    try {
      traffic = await client.adminGetClientTraffic(node.uuid);
    } catch (e) {
      _toast('加载流量账期失败：$e');
      return;
    }
    if (!mounted) return;

    final p = context.sao;
    String mode = const ['agent', 'monthly', 'fixed_days'].contains(traffic.mode)
        ? traffic.mode
        : 'agent';
    final resetDayCtrl = TextEditingController(text: traffic.resetDay.toString());
    final intervalCtrl = TextEditingController(text: traffic.intervalDays.toString());
    final tzCtrl = TextEditingController(
      text: traffic.timezone.isEmpty ? 'Asia/Shanghai' : traffic.timezone,
    );
    final calUpGbCtrl = TextEditingController(
      text: (traffic.effectiveUp / (1024 * 1024 * 1024)).toStringAsFixed(2),
    );
    final calDownGbCtrl = TextEditingController(
      text: (traffic.effectiveDown / (1024 * 1024 * 1024)).toStringAsFixed(2),
    );
    final noteCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${node.name} · 流量账期与校准',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SaoCard(
                  nested: true,
                  radius: 12,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '当前有效流量：↑ ${KomariFormatters.formatBytes(traffic.effectiveUp)} · ↓ ${KomariFormatters.formatBytes(traffic.effectiveDown)}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '模式：${traffic.mode} · 时区：${traffic.timezone.isEmpty ? '默认' : traffic.timezone}',
                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: '账期统计模式'),
                  items: const [
                    DropdownMenuItem(value: 'agent', child: Text('跟随 Agent 原始计数')),
                    DropdownMenuItem(value: 'monthly', child: Text('按月重置 (monthly)')),
                    DropdownMenuItem(value: 'fixed_days', child: Text('固定天数周期 (fixed_days)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setModal(() => mode = v);
                  },
                ),
                const SizedBox(height: 10),
                if (mode == 'monthly')
                  TextField(
                    controller: resetDayCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '每月重置日 (1-31)'),
                  ),
                if (mode == 'fixed_days')
                  TextField(
                    controller: intervalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '周期天数'),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: tzCtrl,
                  decoration: const InputDecoration(
                    labelText: 'IANA 时区',
                    hintText: 'Asia/Shanghai',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await client.adminUpdateTrafficConfig(
                        uuid: node.uuid,
                        mode: mode,
                        resetDay: int.tryParse(resetDayCtrl.text.trim()) ?? 1,
                        intervalDays: int.tryParse(intervalCtrl.text.trim()) ?? 30,
                        timezone: tzCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      _toast('流量周期配置已更新');
                    } catch (e) {
                      _toast('更新失败：$e');
                    }
                  },
                  child: const Text('保存账期配置'),
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 10),
                Text(
                  '手动校准当前周期流量（GB）',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: calUpGbCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '目标上行 (GB)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: calDownGbCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '目标下行 (GB)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: '操作备注（可选）'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: p.danger),
                        onPressed: () async {
                          try {
                            await client.adminResetTrafficCycle(
                              node.uuid,
                              note: noteCtrl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast('已重置当期流量');
                          } catch (e) {
                            _toast('重置失败：$e');
                          }
                        },
                        child: const Text('清零重置周期'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          final upGb = double.tryParse(calUpGbCtrl.text.trim());
                          final dnGb = double.tryParse(calDownGbCtrl.text.trim());
                          try {
                            await client.adminCalibrateTraffic(
                              uuid: node.uuid,
                              targetUp: upGb == null
                                  ? null
                                  : (upGb * 1024 * 1024 * 1024).round(),
                              targetDown: dnGb == null
                                  ? null
                                  : (dnGb * 1024 * 1024 * 1024).round(),
                              note: noteCtrl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast('流量已校准');
                          } catch (e) {
                            _toast('校准失败：$e');
                          }
                        },
                        child: const Text('应用校准'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    for (final c in [resetDayCtrl, intervalCtrl, tzCtrl, calUpGbCtrl, calDownGbCtrl, noteCtrl]) {
      c.dispose();
    }
  }

  Future<void> _deleteNode(NodeInfo node) async {
    final p = context.sao;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除节点'),
        content: Text('确定永久删除节点「${node.name}」及其历史流量与监控记录？此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(activeClientProvider)?.adminRemoveClient(node.uuid);
      _toast('已删除「${node.name}」');
      await _load();
      await ref.read(clusterProvider.notifier).refreshNodesMetadata();
    } catch (e) {
      _toast('删除失败：$e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Scaffold(
      appBar: AppBar(
        title: Text('节点管理 (${_nodes.length})'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNode,
        backgroundColor: p.brand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('新增节点'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? SaoEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: '加载节点失败',
                  subtitle: _error,
                  actionLabel: '重试',
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    itemCount: _nodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final n = _nodes[i];
                      return SaoCard(
                        padding: const EdgeInsets.all(14),
                        radius: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(n.flagEmoji, style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              n.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (n.hidden) ...[
                                            const SizedBox(width: 6),
                                            SaoBadge(
                                              label: '隐藏',
                                              color: p.textMuted,
                                              fontSize: 10,
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        '权重 ${n.weight}${n.group.isNotEmpty ? ' · ${n.group}' : ''}${n.ipv4.isNotEmpty ? ' · ${n.ipv4}' : ''}${n.version.isNotEmpty ? ' · Agent ${n.version}' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _MiniAction(
                                  icon: Icons.edit_outlined,
                                  label: '编辑',
                                  onTap: () => _editNode(n),
                                ),
                                _MiniAction(
                                  icon: Icons.code_rounded,
                                  label: '安装脚本',
                                  onTap: () => _copyInstallCommand(n),
                                ),
                                _MiniAction(
                                  icon: Icons.tune_rounded,
                                  label: '流量校准',
                                  onTap: () => _openTrafficSheet(n),
                                ),
                                _MiniAction(
                                  icon: Icons.delete_outline_rounded,
                                  label: '删除',
                                  color: p.danger,
                                  onTap: () => _deleteNode(n),
                                ),
                              ],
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

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final c = color ?? p.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: p.cardNested,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: p.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: c),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
