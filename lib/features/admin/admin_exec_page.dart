import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../core/network/rpc_models.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';

class AdminExecPage extends ConsumerStatefulWidget {
  const AdminExecPage({super.key});

  @override
  ConsumerState<AdminExecPage> createState() => _AdminExecPageState();
}

class _AdminExecPageState extends ConsumerState<AdminExecPage> {
  final _cmdCtrl = TextEditingController();
  final Set<String> _selectedUuids = {};
  List<ExecTask> _history = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadHistory);
  }

  @override
  void dispose() {
    _cmdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await client.adminGetTasks();
      if (!mounted) return;
      setState(() {
        _history = list;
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

  Future<void> _execute({String? twoFactorCode}) async {
    final cmd = _cmdCtrl.text.trim();
    if (cmd.isEmpty) {
      _toast('请输入要执行的命令');
      return;
    }
    if (_selectedUuids.isEmpty) {
      _toast('请至少选择一个目标节点');
      return;
    }
    final client = ref.read(activeClientProvider);
    if (client == null) return;

    setState(() => _sending = true);
    try {
      final taskId = await client.adminExec(
        command: cmd,
        clients: _selectedUuids.toList(),
        twoFactorCode: twoFactorCode,
      );
      _toast('命令已下发（任务 $taskId）');
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _loadHistory();
    } on KomariException catch (e) {
      if (e.needs2FA && mounted) {
        setState(() => _sending = false);
        final code = await showTwoFactorPrompt(
          context,
          title: e.kind == KomariErrorKind.twoFactorInvalid
              ? '2FA 验证码错误，请重新输入'
              : '远程命令二次验证',
          subtitle: 'Komari 对远程执行强制要求 2FA 校验（使用 API Key 可免重复验证）。',
        );
        if (code != null && code.isNotEmpty) {
          await _execute(twoFactorCode: code);
        }
        return;
      }
      _toast('执行失败：${e.message}');
    } catch (e) {
      _toast('执行失败：$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final cluster = ref.watch(clusterProvider);
    final nameByUuid = {for (final n in cluster.nodes) n.uuid: n.name};
    final onlineBundles = cluster.bundles.where((b) => b.isOnline).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('批量命令执行'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadHistory),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            SaoCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '选择目标节点 (${_selectedUuids.length}/${onlineBundles.length} 在线)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_selectedUuids.length == onlineBundles.length) {
                              _selectedUuids.clear();
                            } else {
                              _selectedUuids
                                ..clear()
                                ..addAll(onlineBundles.map((b) => b.info.uuid));
                            }
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _selectedUuids.length == onlineBundles.length
                              ? '取消全选'
                              : '全选在线',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final b in onlineBundles)
                        FilterChip(
                          label: Text(
                            '${b.info.flagEmoji} ${b.info.name}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _selectedUuids.contains(b.info.uuid),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _selectedUuids.add(b.info.uuid);
                            } else {
                              _selectedUuids.remove(b.info.uuid);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _cmdCtrl,
                    minLines: 2,
                    maxLines: 5,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Shell / PowerShell 命令',
                      hintText: '例如 uptime && free -h',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _sending ? null : () => _execute(),
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded, size: 19),
                    label: Text(_sending ? '正在下发…' : '立即执行'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '执行历史 (${_history.length})',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SaoEmptyState(
                icon: Icons.error_outline_rounded,
                title: '加载历史失败',
                subtitle: _error,
                actionLabel: '重试',
                onAction: _loadHistory,
              )
            else if (_history.isEmpty)
              SaoCard(
                nested: true,
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text('暂无执行记录', style: TextStyle(color: p.textMuted)),
                ),
              )
            else
              for (final t in _history) ...[
                SaoCard(
                  padding: EdgeInsets.zero,
                  radius: 15,
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    shape: const Border(),
                    title: Text(
                      t.command,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'ID: ${t.taskId} · ${t.results.length}/${t.clients.length} 返回',
                      style: TextStyle(fontSize: 11, color: p.textMuted),
                    ),
                    children: [
                      if (t.results.isEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '等待节点返回输出…下拉可刷新',
                            style: TextStyle(fontSize: 12, color: p.textMuted),
                          ),
                        )
                      else
                        for (final r in t.results)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: p.cardNested,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        nameByUuid[r.client] ?? r.client,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    SaoBadge(
                                      label: r.exitCode == null
                                          ? '运行中'
                                          : 'Exit ${r.exitCode}',
                                      color: r.exitCode == 0
                                          ? p.success
                                          : (r.exitCode == null
                                              ? p.warning
                                              : p.danger),
                                      fontSize: 10,
                                    ),
                                  ],
                                ),
                                if (r.result.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    r.result.trimRight(),
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
