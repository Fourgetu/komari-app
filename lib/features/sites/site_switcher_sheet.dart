import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../data/models/server_profile.dart';
import '../../shared/widgets/sao_widgets.dart';
import 'site_editor_sheet.dart';

/// Quick bottom sheet for switching, editing, or adding multiple Komari instances.
Future<void> showSiteSwitcherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _SiteSwitcherSheet(),
  );
}

class _SiteSwitcherSheet extends ConsumerWidget {
  const _SiteSwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.sao;
    final state = ref.watch(serversProvider);

    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: p.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '切换 Komari 站点',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await showSiteEditorSheet(context);
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('添加'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: state.servers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final s = state.servers[i];
                final selected = s.id == state.activeId;
                return SaoCard(
                  nested: !selected,
                  radius: 14,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderColor: selected ? p.brand : null,
                  onTap: () async {
                    await ref.read(serversProvider.notifier).selectServer(s.id);
                    ref.read(nodeFilterProvider.notifier).reset();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: selected ? p.brandSoft : p.card,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: selected ? p.brand.withValues(alpha: 0.4) : p.border,
                          ),
                        ),
                        child: Icon(
                          selected ? Icons.check_circle_rounded : Icons.dns_outlined,
                          color: selected ? p.brand : p.textMuted,
                          size: 20,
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
                                    s.displayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                SaoBadge(
                                  label: s.authMode == AuthMode.guest
                                      ? 'Guest'
                                      : (s.authMode == AuthMode.apiKey
                                          ? 'API Key'
                                          : 'Admin'),
                                  color: s.authMode == AuthMode.guest
                                      ? p.textMuted
                                      : p.brand,
                                  fontSize: 10.5,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.hostLabel}${s.lastServerVersion != null ? ' · v${s.lastServerVersion}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '编辑 / 登录',
                        icon: Icon(Icons.edit_outlined, size: 18, color: p.textSecondary),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await showSiteEditorSheet(context, existing: s);
                        },
                      ),
                      if (state.servers.length > 1)
                        IconButton(
                          tooltip: '删除站点',
                          icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: ctx,
                              builder: (d) => AlertDialog(
                                title: const Text('移除站点'),
                                content: Text('确定移除「${s.displayTitle}」及其本地加密凭证？'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(d, false),
                                    child: const Text('取消'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: p.danger),
                                    onPressed: () => Navigator.pop(d, true),
                                    child: const Text('移除'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await ref.read(serversProvider.notifier).deleteServer(s.id);
                            }
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
