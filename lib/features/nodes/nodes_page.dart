import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/sao_widgets.dart';
import '../../shared/widgets/server_node_card.dart';

class NodesPage extends ConsumerStatefulWidget {
  const NodesPage({super.key});

  @override
  ConsumerState<NodesPage> createState() => _NodesPageState();
}

class _NodesPageState extends ConsumerState<NodesPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final cluster = ref.watch(clusterProvider);
    final filter = ref.watch(nodeFilterProvider);
    final nodes = ref.watch(filteredNodesProvider);
    final settings = ref.watch(settingsProvider);
    final client = ref.watch(activeClientProvider);
    final regionCounts = cluster.regionCounts;

    if (_searchCtrl.text != filter.search) {
      _searchCtrl.text = filter.search;
    }

    return Column(
      children: [
        // Sticky search + view & sort + white-pill region chips toolbar
        Container(
          color: p.canvas,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) =>
                          ref.read(nodeFilterProvider.notifier).setSearch(v),
                      decoration: InputDecoration(
                        fillColor: p.card,
                        hintText: '搜索节点名称、地区、系统或标签…',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        suffixIcon: filter.search.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  ref
                                      .read(nodeFilterProvider.notifier)
                                      .setSearch('');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ToolbarIconBtn(
                    tooltip: settings.compactCards ? '切换完整卡片' : '切换紧凑视图',
                    icon: settings.compactCards
                        ? Icons.view_agenda_outlined
                        : Icons.view_list_rounded,
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .update((s) => s.copyWith(compactCards: !s.compactCards)),
                  ),
                  const SizedBox(width: 6),
                  _ToolbarIconBtn(
                    tooltip: '排序：${filter.sortField.label}',
                    icon: Icons.sort_rounded,
                    highlighted:
                        filter.sortField != NodeSortField.weight || !filter.ascending,
                    onTap: () => _showSortSheet(context, filter),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 32,
                child: ListView(
                  padding: EdgeInsets.zero,
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterPill(
                      flag: '🌐',
                      label: '全部',
                      count: cluster.totalCount,
                      selected: filter.region == 'ALL',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(nodeFilterProvider.notifier).setRegion('ALL');
                      },
                    ),
                    const SizedBox(width: 6),
                    for (final entry in regionCounts.entries) ...[
                      _FilterPill(
                        flag: KomariFormatters.regionFlagEmoji(entry.key),
                        label: entry.key,
                        count: entry.value,
                        selected: filter.region == entry.key,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(nodeFilterProvider.notifier)
                              .setRegion(entry.key);
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (cluster.offlineCount > 0) ...[
                      const SizedBox(width: 4),
                      _FilterPill(
                        flag: '●',
                        label: '离线',
                        count: cluster.offlineCount,
                        selected: filter.onlineFilter == OnlineFilter.offline,
                        color: p.danger,
                        onTap: () => ref
                            .read(nodeFilterProvider.notifier)
                            .setOnline(
                              filter.onlineFilter == OnlineFilter.offline
                                  ? OnlineFilter.all
                                  : OnlineFilter.offline,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: p.brand,
            onRefresh: () async {
              await ref.read(clusterProvider.notifier).refreshAll();
              await HapticFeedback.lightImpact();
            },
            child: cluster.isInitialLoading && cluster.nodes.isEmpty
                ? ListView(
                    padding: EdgeInsets.fromLTRB(12, 8, 12, 28 + bottomInset),
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        const SaoSkeleton(height: 64, radius: 16),
                        if (i < 5) const SizedBox(height: 10),
                      ],
                    ],
                  )
                : nodes.isEmpty
                    ? ListView(
                    padding: EdgeInsets.only(bottom: 28 + bottomInset),
                    children: [
                      const SizedBox(height: 60),
                      SaoEmptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: cluster.nodes.isEmpty
                            ? '暂无节点数据'
                            : '没有匹配的服务器',
                        subtitle: cluster.nodes.isEmpty
                            ? '下拉刷新或检查站点连接状态。'
                            : '尝试清除搜索关键词或切换地区筛选。',
                        actionLabel: cluster.nodes.isEmpty ? '刷新' : '重置筛选',
                        onAction: () {
                          if (cluster.nodes.isEmpty) {
                            ref.read(clusterProvider.notifier).refreshAll();
                          } else {
                            _searchCtrl.clear();
                            ref.read(nodeFilterProvider.notifier).reset();
                          }
                        },
                      ),
                    ],
                  )
                    : ListView(
                    padding: EdgeInsets.fromLTRB(12, 2, 12, 28 + bottomInset),
                    children: [
                      SaoSectionPanel(
                        padding: const EdgeInsets.fromLTRB(3, 12, 3, 12),
                        child: Column(
                          children: [
                            for (var i = 0; i < nodes.length; i++) ...[
                              settings.compactCards
                                  ? CompactServerNodeCard(
                                      bundle: nodes[i],
                                      onTap: () => context.push(
                                        '/node/${nodes[i].info.uuid}',
                                      ),
                                    )
                                  : ServerNodeCard(
                                      bundle: nodes[i],
                                      daily: cluster.todayTraffic[nodes[i].info.uuid],
                                      expiryWarningDays: settings.expiryWarningDays,
                                      onTap: () => context.push(
                                        '/node/${nodes[i].info.uuid}',
                                      ),
                                      onTapTodayTraffic: () => showTodayTrafficModal(
                                        context,
                                        client: client,
                                        bundle: nodes[i],
                                        cachedDaily:
                                            cluster.todayTraffic[nodes[i].info.uuid],
                                      ),
                                    ),
                              if (i < nodes.length - 1) const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  void _showSortSheet(BuildContext context, NodeFilterState current) {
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
              '服务器排序',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            for (final field in NodeSortField.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  field.label,
                  style: TextStyle(
                    fontWeight: current.sortField == field
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: current.sortField == field ? p.brand : p.textPrimary,
                  ),
                ),
                trailing: current.sortField == field
                    ? SaoBadge(
                        label: current.ascending ? '升序 ↑' : '降序 ↓',
                        color: p.brand,
                      )
                    : null,
                onTap: () {
                  ref.read(nodeFilterProvider.notifier).setSort(field);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIconBtn extends StatelessWidget {
  const _ToolbarIconBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(p.nestedRadius),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: highlighted ? p.brandSoft : p.card,
            borderRadius: BorderRadius.circular(p.nestedRadius),
            border: Border.all(
              color: highlighted ? p.brandSoftBorder : p.border,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: highlighted ? p.brand : p.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.flag,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String flag;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final activeColor = color ?? p.brand;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.fromLTRB(9, 4, 6, 4),
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.14) : p.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? activeColor : p.border,
            width: selected ? 1.2 : 0.9,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              flag,
              style: TextStyle(
                fontSize: 12,
                color: color,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? activeColor : p.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor.withValues(alpha: 0.18)
                    : p.cardNested,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: selected ? activeColor : p.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
