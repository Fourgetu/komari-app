import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/sao_theme.dart';
import '../../core/utils/cpu_benchmark.dart';
import 'sao_widgets.dart';

/// Semantic accent colour for a [CpuBenchmarkTier], aligned with
/// `komari-theme-Glassmorphism`'s S/A/B/C/D palette.
Color cpuBenchmarkTierColor(
  CpuBenchmarkTier tier,
  SaoPalette p,
  Brightness brightness,
) => switch (tier) {
  CpuBenchmarkTier.s =>
    brightness == Brightness.dark
        ? const Color(0xFFEAB308)
        : const Color(0xFFCA8A04),
  CpuBenchmarkTier.a => const Color(0xFF3B82F6),
  CpuBenchmarkTier.b => const Color(0xFF22C55E),
  CpuBenchmarkTier.c => const Color(0xFFF97316),
  CpuBenchmarkTier.d => const Color(0xFFF87171),
  CpuBenchmarkTier.unknown => p.textMuted,
};

/// Compact CPU model + offline tier progress bar + PassMark lookup button,
/// designed to sit cleanly at the top of the node detail system info card.
class CpuBenchmarkTile extends StatelessWidget {
  const CpuBenchmarkTile({
    super.key,
    required this.cpuName,
    required this.cpuCores,
  });

  final String cpuName;
  final int cpuCores;

  Future<void> _openPassMark() async {
    final uri = Uri.parse(getPassMarkCpuLookupUrl(cpuName));
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final brightness = Theme.of(context).brightness;
    final trimmed = cpuName.trim();
    final rating = getCpuBenchmarkRating(trimmed);
    final tierColor = cpuBenchmarkTierColor(rating.tier, p, brightness);
    final displayCpu =
        '${trimmed.isEmpty ? '-' : trimmed}${cpuCores > 0 ? ' ($cpuCores vCPU)' : ''}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(
        color: p.card.withValues(alpha: brightness == Brightness.dark ? 0.65 : 0.88),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.borderSubtle, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'CPU',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.textMuted,
                ),
              ),
              const Spacer(),
              if (trimmed.isNotEmpty)
                InkWell(
                  onTap: _openPassMark,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: p.cardNested,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: p.border.withValues(alpha: 0.75),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          size: 12.5,
                          color: p.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'CPU Mark 排行',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 10.5,
                          color: p.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            displayCpu,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => showCpuBenchmarkSheet(
              context,
              cpuName: trimmed,
              cpuCores: cpuCores,
              rating: rating,
            ),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    child: Text(
                      rating.tier.code,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: tierColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 6,
                        color: p.border.withValues(alpha: 0.5),
                        alignment: Alignment.centerLeft,
                        child: AnimatedFractionallySizedBox(
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          widthFactor: rating.tier.fraction,
                          heightFactor: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              color: tierColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rating.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows local CPU tier rating details and a button to open PassMark CPU Mark.
Future<void> showCpuBenchmarkSheet(
  BuildContext context, {
  required String cpuName,
  required int cpuCores,
  required CpuBenchmarkRating rating,
}) async {
  final p = context.sao;
  final brightness = Theme.of(context).brightness;
  final tierColor = cpuBenchmarkTierColor(rating.tier, p, brightness);
  final query = normalizeCpuBenchmarkQuery(cpuName);
  final vcpuNote = cpuCores > 0 ? '当前 $cpuCores vCPU' : '当前实例';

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
                  Icon(Icons.memory_rounded, size: 18, color: tierColor),
                  const SizedBox(width: 8),
                  Text(
                    'CPU 近似分级',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tierColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${rating.tier.code} · ${rating.label}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: tierColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SaoCard(
                nested: true,
                radius: 12,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      '${cpuName.isEmpty ? '-' : cpuName}${cpuCores > 0 ? ' ($cpuCores vCPU)' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 7,
                        color: p.border.withValues(alpha: 0.5),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: rating.tier.fraction,
                          heightFactor: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              color: tierColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (query.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '检索型号：$query',
                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '参考公开天梯与型号代际的本地近似分级，不代表$vcpuNote的实测性能。${rating.description}。',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    launchUrl(
                      Uri.parse(getPassMarkCpuLookupUrl(cpuName)),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('在 PassMark 查看 CPU Mark 排行'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
