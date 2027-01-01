import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Color tokens matching the Stitch Breeze (Dark Mode) design system,
/// with graceful light-mode fallbacks when the app is in light theme.
class BreezePalette {
  final bool isDark;
  final Color background;
  final Color surface;
  final Color surface2;
  final Color line;
  final Color ink;
  final Color ink2;
  final Color primary;
  final Color primarySoft;
  final Color secondary;
  final Color tertiary;
  final Color success;
  final Color warning;
  final Color danger;

  const BreezePalette._({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.ink,
    required this.ink2,
    required this.primary,
    required this.primarySoft,
    required this.secondary,
    required this.tertiary,
    required this.success,
    required this.warning,
    required this.danger,
  });

  factory BreezePalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    if (isDark) {
      return const BreezePalette._(
        isDark: true,
        background: Color(0xFF101112),
        surface: Color(0xFF1C1D1E),
        surface2: Color(0xFF252628),
        line: Color(0xFF313336),
        ink: Color(0xFFF5F6F8),
        ink2: Color(0xFFA9ABAF),
        primary: Color(0xFF03A751),
        primarySoft: Color(0xFF163920),
        secondary: Color(0xFFA3A0F4),
        tertiary: Color(0xFFE7A85B),
        success: Color(0xFF60CB7C),
        warning: Color(0xFFF5B34C),
        danger: Color(0xFFF86F69),
      );
    }
    return BreezePalette._(
      isDark: false,
      background: scheme.surface,
      surface: scheme.surfaceContainerLow,
      surface2: scheme.surfaceContainerHighest,
      line: scheme.outlineVariant.withValues(alpha: 0.65),
      ink: scheme.onSurface,
      ink2: scheme.onSurfaceVariant,
      primary: const Color(0xFF03A751),
      primarySoft: const Color(0xFF03A751).withValues(alpha: 0.14),
      secondary: const Color(0xFF7B77E8),
      tertiary: const Color(0xFFD99138),
      success: const Color(0xFF0E8A46),
      warning: const Color(0xFFC87F0A),
      danger: scheme.error,
    );
  }

  List<Color> get chartPalette => [
        primary,
        secondary,
        tertiary,
        success,
        warning,
        danger,
      ];
}

class BreezeCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  const BreezeCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = BreezePalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? p.primarySoft : p.surface2,
        shape: CircleBorder(
          side: BorderSide(color: active ? p.primary : p.line, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 19,
              color: active ? p.primary : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class BreezeStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final Color? backgroundColor;

  const BreezeStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? color.withValues(alpha: 0.14);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    );
  }
}

class BreezeProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const BreezeProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final p = BreezePalette.of(context);
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: p.surface2),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: clamped,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BreezeSparkline extends StatelessWidget {
  final Color color;
  final List<double> points;

  const BreezeSparkline({
    super.key,
    required this.color,
    this.points = const [0.25, 0.45, 0.6, 0.8],
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(36, 14),
      painter: _SparklinePainter(color: color, points: points),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final Color color;
  final List<double> points;

  _SparklinePainter({required this.color, required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * (size.width - 2) + 1;
      final y = (points[i].clamp(0.0, 1.0)) * (size.height - 4) + 2;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.points != points;
}

class BreezeStatTile extends StatelessWidget {
  final String label;
  final String badgeText;
  final Color badgeColor;
  final String valueText;
  final String footLeft;
  final String footRight;
  final double progress;
  final Color progressColor;
  final List<double> sparkPoints;
  final VoidCallback? onTap;

  const BreezeStatTile({
    super.key,
    required this.label,
    required this.badgeText,
    required this.badgeColor,
    required this.valueText,
    required this.footLeft,
    required this.footRight,
    required this.progress,
    required this.progressColor,
    required this.sparkPoints,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = BreezePalette.of(context);
    final theme = Theme.of(context);

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: p.ink2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    badgeText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: badgeColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        valueText,
                        maxLines: 1,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  BreezeSparkline(color: progressColor, points: sparkPoints),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      footLeft,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: p.ink2,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      footRight,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: p.ink2,
                        fontSize: 10.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              BreezeProgressBar(value: progress, color: progressColor, height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class BreezeDonutSegment {
  final String label;
  final int cents;
  final String formattedAmount;
  final Color color;

  const BreezeDonutSegment({
    required this.label,
    required this.cents,
    required this.formattedAmount,
    required this.color,
  });
}

class BreezeDonutRing extends StatelessWidget {
  final List<BreezeDonutSegment> segments;
  final int totalCents;
  final String centerAmount;
  final String centerSubtitle;

  const BreezeDonutRing({
    super.key,
    required this.segments,
    required this.totalCents,
    required this.centerAmount,
    required this.centerSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final p = BreezePalette.of(context);
    final theme = Theme.of(context);

    return SizedBox(
      width: 122,
      height: 122,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(122, 122),
            painter: _DonutPainter(
              segments: segments,
              totalCents: totalCents,
              trackColor: p.surface2,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    centerAmount,
                    maxLines: 1,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  centerSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: p.ink2,
                    fontSize: 10.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<BreezeDonutSegment> segments;
  final int totalCents;
  final Color trackColor;

  _DonutPainter({
    required this.segments,
    required this.totalCents,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 11.5;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (totalCents <= 0 || segments.isEmpty) return;

    const fullCircle = math.pi * 2;
    const gap = 0.08;
    var startAngle = -math.pi / 2;

    for (final seg in segments) {
      if (seg.cents <= 0) continue;
      final fraction = (seg.cents / totalCents).clamp(0.0, 1.0);
      final rawSweep = fraction * fullCircle;
      final sweep = math.max(0.04, rawSweep - (segments.length > 1 ? gap : 0));

      final segPaint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, startAngle, sweep, false, segPaint);
      startAngle += rawSweep;
      if (startAngle > -math.pi / 2 + fullCircle) break;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.totalCents != totalCents ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.segments != segments;
}
