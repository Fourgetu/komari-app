import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';

/// Insets major dashboard sections without adding another visual layer.
class SaoSectionPanel extends StatelessWidget {
  const SaoSectionPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 3, vertical: 14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(padding: padding, child: child);
}

/// Signature soft-tinted pill heading badge (`✦ 监控总览`, `▤ 服务器集群`).
class SaoSectionTag extends StatelessWidget {
  const SaoSectionTag({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: p.brandSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.brandSoftBorder, width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: p.brand),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: p.brand,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean elevated card inheriting current skin's radius, border weight & shadow.
class SaoCard extends StatelessWidget {
  const SaoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius,
    this.nested = false,
    this.onTap,
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? radius;
  final bool nested;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final r = radius ?? (nested ? p.nestedRadius : p.cardRadius);
    final bg = backgroundColor ?? (nested ? p.cardNested : p.card);
    final border = borderColor ?? (nested ? p.borderSubtle : p.border);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(r),
      side: BorderSide(color: border, width: p.borderWidth),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        boxShadow: nested || p.cardShadow.a == 0
            ? null
            : [
                BoxShadow(
                  color: p.cardShadow,
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Rounded-square icon badge matching SAO's `mao-stat-icon-hud`.
class SaoHudIconBox extends StatelessWidget {
  const SaoHudIconBox({
    super.key,
    required this.icon,
    this.color,
    this.size = 24,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final c = color ?? p.brand;
    final useBrandTokens = color == null;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: useBrandTokens ? p.brandSoft : c.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: useBrandTokens ? p.brandSoftBorder : c.withValues(alpha: 0.35),
          width: 0.85,
        ),
      ),
      child: Icon(icon, size: size * 0.56, color: c),
    );
  }
}

/// Compact pill badge with optional leading glowing status dot or icon.
class SaoBadge extends StatelessWidget {
  const SaoBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.borderColor,
    this.showDot = false,
    this.icon,
    this.fontSize = 11.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
    this.onTap,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final Color? borderColor;
  final bool showDot;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final isBrand = color == p.brand || color == p.success;
    final bg = backgroundColor ??
        (isBrand ? p.brandSoft : color.withValues(alpha: 0.12));
    final bd = borderColor ??
        (isBrand ? p.brandSoftBorder : color.withValues(alpha: 0.32));

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bd, width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: p.glowDots
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.65),
                          blurRadius: 5,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[
            Icon(icon, size: fontSize + 1.5, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                height: 1.12,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}

/// Rounded linear progress bar with smooth gradient aligned to the active skin.
class SaoProgressBar extends StatelessWidget {
  const SaoProgressBar({
    super.key,
    required this.percent,
    this.color,
    this.height = 6,
  });

  final double percent;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final clamped = percent.clamp(0.0, 100.0);
    final barColor = color ?? colorForPercent(p, clamped);
    final useGradient = color == null && clamped < 70;
    final widthFactor = clamped <= 0
        ? 0.0
        : (clamped / 100.0).clamp(0.02, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        color: p.rackEmpty,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: widthFactor, end: widthFactor),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (context, animatedWidth, child) => FractionallySizedBox(
            widthFactor: animatedWidth,
            child: child,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: useGradient ? null : barColor,
              gradient: useGradient
                  ? LinearGradient(colors: [p.brandBright, p.brand])
                  : null,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }

  static Color colorForPercent(SaoPalette p, double pct) {
    if (pct >= 88) return p.danger;
    if (pct >= 70) return p.warning;
    return p.brand;
  }
}

class SaoAnimatedNumber extends StatelessWidget {
  const SaoAnimatedNumber({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 600),
    this.textAlign,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final Duration duration;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    final value = double.tryParse(trimmed);
    if (value == null) {
      return Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
      );
    }

    final decimalIndex = trimmed.indexOf('.');
    final decimals = decimalIndex < 0 ? 0 : trimmed.length - decimalIndex - 1;
    final numericStyle = style.copyWith(
      fontFeatures: [
        ...?style.fontFeatures,
        const FontFeature.tabularFigures(),
      ],
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: value, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) => Text(
        animatedValue.toStringAsFixed(decimals),
        style: numericStyle,
        textAlign: textAlign,
        maxLines: maxLines,
      ),
    );
  }
}

class SaoRingGauge extends StatelessWidget {
  const SaoRingGauge({
    super.key,
    required this.percent,
    this.size = 72,
    this.stroke = 7,
    this.center,
    this.color,
  });

  final double percent;
  final double size;
  final double stroke;
  final Widget? center;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final clamped = percent.clamp(0.0, 100.0);
    final fraction = clamped / 100;
    final ringColor = color ?? SaoProgressBar.colorForPercent(p, clamped);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: fraction, end: fraction),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, animatedFraction, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingGaugePainter(
            trackColor: p.rackEmpty,
            color: ringColor,
            fraction: animatedFraction,
            stroke: stroke,
          ),
          child: center == null ? null : Center(child: center),
        ),
      ),
    );
  }
}

class _RingGaugePainter extends CustomPainter {
  const _RingGaugePainter({
    required this.trackColor,
    required this.color,
    required this.fraction,
    required this.stroke,
  });

  final Color trackColor;
  final Color color;
  final double fraction;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (math.min(size.width, size.height) - stroke) / 2,
    );
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (fraction <= 0) return;
    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, valuePaint);
  }

  @override
  bool shouldRepaint(covariant _RingGaugePainter oldDelegate) =>
      oldDelegate.trackColor != trackColor ||
      oldDelegate.color != color ||
      oldDelegate.fraction != fraction ||
      oldDelegate.stroke != stroke;
}

class SaoSkeleton extends StatefulWidget {
  const SaoSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SaoSkeleton> createState() => _SaoSkeletonState();
}

class _SaoSkeletonState extends State<SaoSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Opacity(
        opacity: 0.45 + _controller.value * 0.55,
        child: child,
      ),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: p.rackEmpty,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Soft segmented toggle matching SAO's detail tabs (`负载 | Ping`, `1h | 4h | 1d | 7d`).
class SaoSegmentedPill<T> extends StatelessWidget {
  const SaoSegmentedPill({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.dense = false,
  });

  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final outerR = (p.nestedRadius + 2).clamp(8.0, 16.0);
    final innerR = (outerR - 3).clamp(5.0, 13.0);
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(outerR),
        border: Border.all(color: p.border, width: p.borderWidth),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            GestureDetector(
              onTap: () {
                if (item.value == selected) return;
                HapticFeedback.selectionClick();
                onChanged(item.value);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.symmetric(
                  horizontal: dense ? 10 : 14,
                  vertical: dense ? 5.5 : 7,
                ),
                decoration: BoxDecoration(
                  color: item.value == selected ? p.brandSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(innerR),
                  border: item.value == selected
                      ? Border.all(color: p.brandSoftBorder, width: 0.85)
                      : null,
                ),
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: dense ? 12 : 13,
                    fontWeight: item.value == selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: item.value == selected
                        ? p.brand
                        : p.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Reusable empty/error state card with optional action button.
class SaoEmptyState extends StatelessWidget {
  const SaoEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SaoCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.brandSoftBorder),
                ),
                child: Icon(icon, color: p.brand, size: 26),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal prompt for Komari sensitive-operation TOTP 2FA verification.
Future<String?> showTwoFactorPrompt(
  BuildContext context, {
  String title = '敏感操作二次验证',
  String subtitle = '请输入当前管理员账号的 6 位 TOTP 验证码。',
}) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(subtitle, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: const InputDecoration(
              labelText: '2FA 验证码',
              hintText: '6 位数字',
              counterText: '',
            ),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: const Text('确认'),
        ),
      ],
    ),
  );
  controller.dispose();
  return (result == null || result.isEmpty) ? null : result;
}
