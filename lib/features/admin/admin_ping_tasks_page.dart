import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';

class AdminPingTasksPage extends ConsumerStatefulWidget {
  const AdminPingTasksPage({super.key});

  @override
  ConsumerState<AdminPingTasksPage> createState() => _AdminPingTasksPageState();
}

class _AdminPingTasksPageState extends ConsumerState<AdminPingTasksPage> {
  List<AdminPingTask> _tasks = const [];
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
      final list = await client.adminGetAllPingTasks();
      list.sort((a, b) => a.weight.compareTo(b.weight));
      if (!mounted) return;
      setState(() {
        _tasks = list;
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

  Future<void> _editOrAdd({AdminPingTask? existing}) async {
    final nodes = ref.read(clusterProvider).nodes;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final targetCtrl = TextEditingController(text: existing?.target ?? '');
    final intervalCtrl = TextEditingController(
      text: (existing?.interval ?? 60).toString(),
    );
    String type = const ['icmp', 'tcp', 'http'].contains(existing?.type)
        ? existing!.type
        : 'icmp';
    bool defaultOn = existing?.defaultOn ?? false;
    final selected = Set<String>.from(existing?.clients ?? const []);

    final ok = await showModalBottomSheet<bool>(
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
                  existing == null ? '新增 Ping 探测任务' : '编辑 Ping 任务 #${existing.id}',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: '线路名称',
                    hintText: '例如 福建电信',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: targetCtrl,
                  decoration: const InputDecoration(
                    labelText: '目标地址（IP / 域名:端口 / URL）',
                    hintText: '1.1.1.1 或 example.com:443',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration: const InputDecoration(labelText: '协议'),
                        items: const [
                          DropdownMenuItem(value: 'icmp', child: Text('ICMP')),
                          DropdownMenuItem(value: 'tcp', child: Text('TCP')),
                          DropdownMenuItem(value: 'http', child: Text('HTTP')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModal(() => type = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: intervalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '间隔 (秒)'),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('新节点默认开启', style: TextStyle(fontSize: 13.5)),
                  value: defaultOn,
                  onChanged: (v) => setModal(() => defaultOn = v),
                ),
                Row(
                  children: [
                    Text(
                      '分配节点 (${selected.length}/${nodes.length})',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setModal(() {
                        if (selected.length == nodes.length) {
                          selected.clear();
                        } else {
                          selected
                            ..clear()
                            ..addAll(nodes.map((n) => n.uuid));
                        }
                      }),
                      child: Text(selected.length == nodes.length ? '全不选' : '全选'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in nodes)
                      FilterChip(
                        label: Text('${n.flagEmoji} ${n.name}', style: const TextStyle(fontSize: 11.5)),
                        selected: selected.contains(n.uuid),
                        onSelected: (v) => setModal(() {
                          if (v) {
                            selected.add(n.uuid);
                          } else {
                            selected.remove(n.uuid);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(existing == null ? '创建任务' : '保存修改'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (ok == true) {
      final name = nameCtrl.text.trim();
      final target = targetCtrl.text.trim();
      final interval = (int.tryParse(intervalCtrl.text.trim()) ?? 60).clamp(5, 86400);
      if (name.isNotEmpty && target.isNotEmpty) {
        final client = ref.read(activeClientProvider);
        try {
          if (existing == null) {
            await client?.adminAddPingTask(
              name: name,
              target: target,
              type: type,
              interval: interval,
              clients: selected.toList(),
              defaultOn: defaultOn,
            );
          } else {
            await client?.adminEditPingTask(
              AdminPingTask(
                id: existing.id,
                weight: existing.weight,
                name: name,
                target: target,
                type: type,
                interval: interval,
                clients: selected.toList(),
                defaultOn: defaultOn,
              ),
            );
          }
          await _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('操作失败：$e')),
            );
          }
        }
      }
    }

    nameCtrl.dispose();
    targetCtrl.dispose();
    intervalCtrl.dispose();
  }

  Future<void> _delete(AdminPingTask task) async {
    final p = context.sao;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除探测任务'),
        content: Text('确定删除「${task.name}」(${task.target})？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(activeClientProvider)?.adminDeletePingTasks([task.id]);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Scaffold(
      appBar: AppBar(
        title: Text('Ping 探测任务 (${_tasks.length})'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editOrAdd(),
        backgroundColor: p.brand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('新增任务'),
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
              : _tasks.isEmpty
                  ? SaoEmptyState(
                      icon: Icons.network_ping_rounded,
                      title: '暂无 Ping 任务',
                      subtitle: '添加 ICMP / TCP / HTTP 探测目标以记录三网延迟与丢包。',
                      actionLabel: '新增任务',
                      onAction: () => _editOrAdd(),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        itemCount: _tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final t = _tasks[i];
                          final c = p.pingColorFor(t.name, i);
                          return SaoCard(
                            padding: const EdgeInsets.all(14),
                            radius: 16,
                            onTap: () => _editOrAdd(existing: t),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: c,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              t.name,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          SaoBadge(
                                            label: t.type.toUpperCase(),
                                            color: c,
                                            fontSize: 10,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${t.target} · 每 ${t.interval}s · ${t.clients.length} 台节点${t.defaultOn ? ' · 默认开启' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, color: p.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.danger),
                                  onPressed: () => _delete(t),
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
