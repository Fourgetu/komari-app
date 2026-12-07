import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import 'sao_widgets.dart';

/// Opens a visual bottom sheet letting the user preview and hot-switch between
/// all 6 built-in native skins, Light/Dark mode, and server-theme auto-match.
Future<void> showSkinPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _SkinPickerSheet(),
  );
}

class _SkinPickerSheet extends ConsumerWidget {
  const _SkinPickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.sao;
    final settings = ref.watch(settingsProvider);
    final activeSkin = ref.watch(resolvedSkinProvider);
    final serverTheme = ref.watch(
      clusterProvider.select((s) => s.publicInfo?.theme ?? ''),
    );
    final brightness = Theme.of(context).brightness;

    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
      child: SingleChildScrollView(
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
                Text(
                  '主题与皮肤',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const Spacer(),
                SaoBadge(
                  label: activeSkin.shortTag,
                  color: p.brand,
                  fontSize: 10.5,
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Brightness switcher
            Center(
              child: SaoSegmentedPill<ThemeMode>(
                selected: settings.themeMode,
                items: const [
                  (value: ThemeMode.system, label: '跟随系统'),
                  (value: ThemeMode.light, label: '浅色'),
                  (value: ThemeMode.dark, label: '深色'),
                ],
                onChanged: (m) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(themeMode: m)),
              ),
            ),
            const SizedBox(height: 12),
            // Auto-match server theme toggle
            SaoCard(
              nested: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  '自动匹配服务端主题',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                subtitle: Text(
                  serverTheme.isNotEmpty
                      ? '当前站点 theme: $serverTheme → ${AppSkin.matchServerTheme(serverTheme, fallback: settings.skin).displayName}'
                      : '根据 /api/public 的 theme 字段自动选用对应皮肤',
                  style: TextStyle(fontSize: 11, color: p.textMuted),
                ),
                value: settings.autoMatchServerTheme,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(autoMatchServerTheme: v)),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              settings.autoMatchServerTheme
                  ? '点击任意皮肤将切换为手动锁定'
                  : '选择内置原生皮肤（含完整浅/深色配色与圆角）',
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
            const SizedBox(height: 10),
            SkinPreviewGrid(
              brightness: brightness,
              selectedSkin: activeSkin,
              onSelect: (skin) => ref.read(settingsProvider.notifier).update(
                    (s) => s.copyWith(
                      skin: skin,
                      autoMatchServerTheme: false,
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable 2-column grid of miniature live dashboard skin preview cards.
class SkinPreviewGrid extends StatelessWidget {
  const SkinPreviewGrid({
    super.key,
    required this.brightness,
    required this.selectedSkin,
    required this.onSelect,
  });

  final Brightness brightness;
  final AppSkin selectedSkin;
  final ValueChanged<AppSkin> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: MediaQuery.of(context).size.width >= 560 ? 3 : 2,
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.28,
      children: [
        for (final skin in AppSkin.values)
          _SkinThumbnailCard(
            skin: skin,
            previewPalette: SaoPalette.of(skin, brightness),
            selected: skin == selectedSkin,
            onTap: () => onSelect(skin),
          ),
      ],
    );
  }
}

class _SkinThumbnailCard extends StatelessWidget {
  const _SkinThumbnailCard({
    required this.skin,
    required this.previewPalette,
    required this.selected,
    required this.onTap,
  });

  final AppSkin skin;
  final SaoPalette previewPalette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hostP = context.sao;
    final sp = previewPalette;
    final miniR = (sp.cardRadius * 0.45).clamp(4.0, 10.0);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: sp.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? sp.brand : hostP.border,
            width: selected ? 2.0 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: sp.brand.withValues(alpha: 0.20),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mini dashboard mockup inside the skin's own section shell
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: sp.sectionShell,
                  borderRadius: BorderRadius.circular(miniR + 2),
                  border: Border.all(color: sp.sectionBorder, width: 0.7),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pill + active dot
                    Row(
                      children: [
                        Container(
                          width: 26,
                          height: 7,
                          decoration: BoxDecoration(
                            color: sp.brandSoft,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: sp.brandSoftBorder, width: 0.6),
                          ),
                        ),
                        const Spacer(),
                        if (selected)
                          Icon(Icons.check_circle_rounded, size: 13, color: sp.brand)
                        else
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: sp.brand,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Two mini KPI cards
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: sp.card,
                                borderRadius: BorderRadius.circular(miniR * 0.7),
                                border: Border.all(color: sp.border, width: 0.6),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    width: 14,
                                    height: 3.5,
                                    decoration: BoxDecoration(
                                      color: sp.textPrimary.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [sp.brandBright, sp.brand],
                                      ),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: sp.card,
                                borderRadius: BorderRadius.circular(miniR * 0.7),
                                border: Border.all(color: sp.border, width: 0.6),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  for (final c in sp.heatmapSteps)
                                    Container(
                                      width: 6,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: c,
                                        borderRadius: BorderRadius.circular(1.8),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              skin.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: sp.textPrimary,
              ),
            ),
            Text(
              skin.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 9.5, color: sp.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
