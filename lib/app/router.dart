import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/admin/admin_exec_page.dart';
import '../features/admin/admin_hub_page.dart';
import '../features/admin/admin_nodes_page.dart';
import '../features/admin/admin_ops_pages.dart';
import '../features/admin/admin_ping_tasks_page.dart';
import '../features/node_detail/node_detail_page.dart';
import '../features/nodes/nodes_page.dart';
import '../features/overview/overview_page.dart';
import '../features/settings/settings_page.dart';
import '../features/sites/site_editor_sheet.dart';
import '../features/sites/site_switcher_sheet.dart';
import '../shared/widgets/sao_widgets.dart';
import '../shared/widgets/skin_picker_sheet.dart';
import 'providers.dart';
import 'theme/sao_theme.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createKomariRouter() {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/overview',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _KomariShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/overview',
                builder: (ctx, _) => Consumer(
                  builder: (ctx, ref, _) => OverviewPage(
                    onJumpToNodesRegion: (region) {
                      ref.read(nodeFilterProvider.notifier).setRegion(region);
                      ctx.go('/nodes');
                    },
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nodes',
                builder: (_, _) => const NodesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin',
                builder: (_, _) => const AdminHubPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/node/:uuid',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => NodeDetailPage(
          uuid: state.pathParameters['uuid'] ?? '',
        ),
      ),
      GoRoute(
        path: '/admin/nodes',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminNodesPage(),
      ),
      GoRoute(
        path: '/admin/ping',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminPingTasksPage(),
      ),
      GoRoute(
        path: '/admin/exec',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminExecPage(),
      ),
      GoRoute(
        path: '/admin/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminOfflineNotificationsPage(),
      ),
      GoRoute(
        path: '/admin/logs',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminLogsPage(),
      ),
      GoRoute(
        path: '/admin/sessions',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const AdminSessionsPage(),
      ),
    ],
  );
}

class _KomariShell extends ConsumerWidget {
  const _KomariShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.sao;
    final server = ref.watch(activeServerProvider);
    final cluster = ref.watch(clusterProvider);
    final settings = ref.watch(settingsProvider);
    final visible = cluster.me.isAdmin ? [0, 1, 2, 3] : [0, 1, 3];
    var selectedIndex = visible.indexOf(shell.currentIndex);
    if (selectedIndex < 0) {
      selectedIndex = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) shell.goBranch(0);
      });
    }

    final title = cluster.publicInfo?.sitename.isNotEmpty == true
        ? cluster.publicInfo!.sitename
        : (server?.displayTitle ?? 'Komari');
    final destinations = [
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard_rounded),
        label: '总览',
      ),
      NavigationDestination(
        icon: Badge(
          isLabelVisible: cluster.offlineCount > 0,
          backgroundColor: p.danger,
          label: Text('${cluster.offlineCount}'),
          child: const Icon(Icons.dns_outlined),
        ),
        selectedIcon: Badge(
          isLabelVisible: cluster.offlineCount > 0,
          backgroundColor: p.danger,
          label: Text('${cluster.offlineCount}'),
          child: const Icon(Icons.dns_rounded),
        ),
        label: '节点',
      ),
      const NavigationDestination(
        icon: Icon(Icons.admin_panel_settings_outlined),
        selectedIcon: Icon(Icons.admin_panel_settings_rounded),
        label: '管理',
      ),
      const NavigationDestination(
        icon: Icon(Icons.tune_outlined),
        selectedIcon: Icon(Icons.tune_rounded),
        label: '设置',
      ),
    ];

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 12,
        title: InkWell(
          onTap: () => showSiteSwitcherSheet(context),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.brandSoftBorder, width: 1.0),
                  ),
                  child: Icon(Icons.radar_rounded, size: 16, color: p.brand),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 17,
                  color: p.textMuted,
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (server != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: SaoBadge(
                label: cluster.me.isAdmin ? 'Admin' : 'Guest',
                color: cluster.me.isAdmin ? p.brand : p.textMuted,
                fontSize: 10.5,
                onTap: () => showSiteEditorSheet(context, existing: server),
              ),
            ),
          IconButton(
            tooltip: '切换皮肤（${p.skin.displayName}）',
            icon: Icon(
              Icons.palette_outlined,
              size: 20,
              color: p.brand,
            ),
            onPressed: () => showSkinPickerSheet(context),
          ),
          IconButton(
            tooltip: '切换浅色/深色',
            icon: Icon(
              settings.themeMode == ThemeMode.dark
                  ? Icons.dark_mode_outlined
                  : (settings.themeMode == ThemeMode.light
                      ? Icons.light_mode_outlined
                      : Icons.brightness_auto_outlined),
              size: 20,
              color: p.textSecondary,
            ),
            onPressed: () {
              final next = switch (settings.themeMode) {
                ThemeMode.system => ThemeMode.light,
                ThemeMode.light => ThemeMode.dark,
                ThemeMode.dark => ThemeMode.system,
              };
              ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(themeMode: next));
            },
          ),
        ],
      ),
      body: shell,
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.card.withValues(alpha: 0.78),
              border: Border(top: BorderSide(color: p.borderSubtle)),
            ),
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) {
                final branch = visible[index];
                if (branch != shell.currentIndex) {
                  HapticFeedback.selectionClick();
                }
                shell.goBranch(
                  branch,
                  initialLocation: branch == shell.currentIndex,
                );
              },
              destinations: [
                for (final index in visible) destinations[index],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
