import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../l10n/app_strings.dart';
import 'aw_tokens.dart';

// =============================================================================
// PORTAL PRIMITIVES — 1:1 port of `src/components/app-portal/ui/primitives.tsx`
// and `src/components/app-portal/report/shared.tsx`
// =============================================================================

enum GlassCardVariant { standard, primary }

typedef AwCardVariant = GlassCardVariant;

enum AwStatusTone { success, info, warn, danger, neutral }

/// Exact port of `<GlassCard>` in `src/components/app-portal/ui/primitives.tsx`
/// and `.aw-glass` / `.aw-glass-primary` in `src/styles/app-portal.css`.
class AwGlassCard extends StatelessWidget {
  final Widget child;
  final GlassCardVariant variant;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool clipContent;

  const AwGlassCard({
    super.key,
    required this.child,
    this.variant = GlassCardVariant.standard,
    this.padding = const EdgeInsets.all(16), // p-4
    this.onTap,
    this.clipContent = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final radius = BorderRadius.circular(t.radius);

    BoxDecoration decoration;
    if (variant == GlassCardVariant.primary) {
      // Soft luminous petrol-teal glass hero card
      decoration = BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: const Alignment(-0.85, -0.85),
          end: const Alignment(0.85, 0.85),
          colors: [
            t.primary.withValues(alpha: t.isDark ? 0.94 : 0.96),
            t.primaryDeep,
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: t.isDark ? 0.18 : 0.22),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: t.primary.withValues(alpha: t.isDark ? 0.42 : 0.30),
            blurRadius: 26,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      );
    } else {
      // Soft frosted-glass surface matching Flash, Onboarding & Auth screens
      decoration = BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.isDark
              ? [
                  const Color(0xFF122334).withValues(alpha: 0.76),
                  const Color(0xFF0C1824).withValues(alpha: 0.64),
                ]
              : [
                  Colors.white.withValues(alpha: 0.82),
                  Colors.white.withValues(alpha: 0.64),
                ],
        ),
        border: Border.all(
          color: t.isDark
              ? Colors.white.withValues(alpha: 0.11)
              : Colors.white.withValues(alpha: 0.94),
          width: 1.1,
        ),
        boxShadow: t.cardShadow,
      );
    }

    Widget content = Container(
      decoration: decoration,
      clipBehavior: clipContent ? Clip.antiAlias : Clip.none,
      padding: padding,
      child: DefaultTextStyle.merge(
        style: AwText.s(
          14,
          color: variant == GlassCardVariant.primary
              ? t.primaryForeground
              : t.text,
        ),
        child: IconTheme.merge(
          data: IconThemeData(
            color: variant == GlassCardVariant.primary
                ? t.primaryForeground
                : t.text,
          ),
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: content,
        ),
      );
    }
    return content;
  }
}

/// Exact port of `<StatusPill>` in `src/components/app-portal/ui/primitives.tsx`.
class AwStatusPill extends StatelessWidget {
  final String? status;
  final String? label;
  final AwStatusTone? tone;

  const AwStatusPill({super.key, this.status, this.label, this.tone});

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final s = (status ?? 'on-track').toLowerCase();
    final displayLabel = label ??
        (s == 'at-risk'
            ? 'At Risk'
            : s == 'off-track'
                ? 'Off Track'
                : s == 'completed'
                    ? 'Completed'
                    : 'On Track');

    Color bg;
    Color fg;
    if (tone != null) {
      switch (tone!) {
        case AwStatusTone.success:
          bg = t.success.withValues(alpha: 0.15);
          fg = t.success;
          break;
        case AwStatusTone.info:
          bg = t.info.withValues(alpha: 0.15);
          fg = t.info;
          break;
        case AwStatusTone.warn:
          bg = t.warning.withValues(alpha: 0.15);
          fg = t.warning;
          break;
        case AwStatusTone.danger:
          bg = t.danger.withValues(alpha: 0.12);
          fg = t.danger;
          break;
        case AwStatusTone.neutral:
          bg = t.textMuted.withValues(alpha: 0.15);
          fg = t.textMuted;
          break;
      }
    } else if (s == 'at-risk') {
      bg = t.warning.withValues(alpha: 0.15);
      fg = t.warning;
    } else if (s == 'off-track') {
      bg = t.danger.withValues(alpha: 0.12);
      fg = t.danger;
    } else {
      bg = t.success.withValues(alpha: 0.15);
      fg = t.success;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.22), width: 0.9),
      ),
      child: Text(
        displayLabel,
        style: AwText.s(11, weight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// Exact port of `getPortfolioRiskLabel` + `getPortfolioRiskBadgeColor` from
/// `src/utils/portfolioRiskVocabulary.ts`.
class AwPortfolioRiskBadge extends StatelessWidget {
  final String? riskLevel;
  final double? riskScore;
  final String? customLabel;
  final bool bold;

  const AwPortfolioRiskBadge({
    super.key,
    this.riskLevel,
    this.riskScore,
    this.customLabel,
    this.bold = false,
  });

  static String normalizeLabel(String? level, [double? score]) {
    if (score != null && !score.isNaN) {
      if (score < 1.75) return 'Conservative';
      if (score <= 2.5) return 'Moderate';
      return 'Aggressive';
    }
    final v = (level ?? '').trim().toLowerCase();
    switch (v) {
      case 'low':
      case 'very low':
      case 'very-low':
      case 'conservative':
        return 'Conservative';
      case 'high':
      case 'very high':
      case 'very-high':
      case 'aggressive':
        return 'Aggressive';
      default:
        return 'Moderate';
    }
  }

  static (Color bg, Color fg) colorsFor(String canonicalLabel) {
    switch (canonicalLabel) {
      case 'Conservative':
        return (Tw.emerald100, Tw.emerald700);
      case 'Aggressive':
        return (Tw.rose100, Tw.rose700);
      default:
        return (Tw.amber100, Tw.amber700);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canonical = normalizeLabel(riskLevel, riskScore);
    final (bg, fg) = colorsFor(canonical);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: bold ? 10 : 8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        customLabel ?? canonical,
        style: AwText.s(
          bold ? 12 : 11,
          weight: bold ? FontWeight.w700 : FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }
}

/// Exact port of `<RiskPill>` for product-level risk (`Very Low`, `Low`, `Medium`, `High`, `Very High`).
class AwProductRiskPill extends StatelessWidget {
  final String? risk;
  final String? level;

  const AwProductRiskPill({super.key, this.risk, this.level});

  @override
  Widget build(BuildContext context) {
    final r = (risk ?? level ?? '').trim().toLowerCase();
    String label = 'Medium';
    if (r == 'very low' || r == 'very-low') {
      label = 'Very Low';
    } else if (r == 'low') {
      label = 'Low';
    } else if (r == 'high') {
      label = 'High';
    } else if (r == 'very high' || r == 'very-high') {
      label = 'Very High';
    }

    Color bg;
    Color fg;
    if (label == 'Very Low' || label == 'Low') {
      bg = Tw.emerald500.withValues(alpha: 0.15);
      fg = Tw.emerald700;
    } else if (label == 'High' || label == 'Very High') {
      bg = Tw.rose500.withValues(alpha: 0.15);
      fg = Tw.rose700;
    } else {
      bg = Tw.amber500.withValues(alpha: 0.15);
      fg = Tw.amber700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AwText.s(11, weight: FontWeight.w500, color: fg),
      ),
    );
  }
}

/// Exact port of `<ProgressBar>` in `src/components/app-portal/ui/primitives.tsx`.
class AwProgressBar extends StatelessWidget {
  final double value; // 0..100
  final bool lightTone;
  final double height;

  const AwProgressBar({
    super.key,
    required this.value,
    this.lightTone = false,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final clamped = value.clamp(0.0, 100.0) / 100.0;
    final trackColor =
        lightTone ? Colors.white.withValues(alpha: 0.25) : t.secondary;
    final fillColor = lightTone ? Colors.white : t.primaryFgAccent;

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: clamped,
        child: Container(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}

/// Exact port of `<ProgressRing>` in `src/components/app-portal/ui/primitives.tsx`.
class AwProgressRing extends StatelessWidget {
  final double value; // 0..100
  final double size;
  final double stroke;
  final Color strokeColor;
  final Color trackColor;
  final Widget? label;
  final Widget? sublabel;

  const AwProgressRing({
    super.key,
    required this.value,
    this.size = 172,
    this.stroke = 14,
    this.strokeColor = const Color(0xFF0BDA6D), // hsl(150 90% 45%)
    this.trackColor = const Color(0x2EFFFFFF), // hsl(0 0% 100% / 0.18)
    this.label,
    this.sublabel,
  });

  @override
  Widget build(BuildContext context) {
    final pct = value.clamp(0.0, 100.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _ProgressRingPainter(
              pct: pct,
              stroke: stroke,
              strokeColor: strokeColor,
              trackColor: trackColor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              label ??
                  Text(
                    '${pct.round()}%',
                    style: AwText.s(
                      36,
                      weight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.0,
                      letterSpacingEm: -0.025,
                    ),
                  ),
              if (sublabel != null) sublabel!,
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final double pct;
  final double stroke;
  final Color strokeColor;
  final Color trackColor;

  _ProgressRingPainter({
    required this.pct,
    required this.stroke,
    required this.strokeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (pct > 0) {
      final arcPaint = Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      final sweepAngle = (pct / 100.0) * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) =>
      oldDelegate.pct != pct ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.trackColor != trackColor;
}

/// Exact port of `<KpiTile>` in `src/components/app-portal/ui/primitives.tsx`.
class AwKpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Widget? badge;
  final Widget? icon;
  final String? accent; // 'emerald' | 'amber' | 'rose' | 'primary'

  const AwKpiTile({
    super.key,
    required this.label,
    required this.value,
    this.badge,
    this.icon,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    Color iconBg = t.primary.withValues(alpha: 0.12);
    Color iconFg = t.primaryFgAccent;
    if (accent == 'emerald') {
      iconBg = Tw.emerald500.withValues(alpha: 0.15);
      iconFg = Tw.emerald600;
    } else if (accent == 'amber') {
      iconBg = Tw.amber500.withValues(alpha: 0.15);
      iconFg = Tw.amber700;
    } else if (accent == 'rose') {
      iconBg = Tw.rose500.withValues(alpha: 0.15);
      iconFg = Tw.rose600;
    }

    return AwGlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: IconTheme(
                data: IconThemeData(color: iconFg, size: 16),
                child: icon!,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AwText.s(11, weight: FontWeight.w500, color: t.textMuted),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AwText.s(18, weight: FontWeight.w700, color: t.text),
                  ),
                ),
              ],
            ),
          ),
          if (badge != null) badge!,
        ],
      ),
    );
  }
}

/// Exact port of `<ColoredKpi>` in `src/components/app-portal/report/shared.tsx`.
class AwColoredKpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final List<Color> gradientColors;
  final String? subtle;
  final double valueFontSize;

  const AwColoredKpi({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    required this.gradientColors,
    this.subtle,
    this.valueFontSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: const Alignment(-0.85, -0.85),
          end: const Alignment(0.85, 0.85),
          colors: gradientColors,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.28),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: AwText.s(
                    10,
                    weight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.90),
                    letterSpacingEm: 0.05,
                  ),
                ),
              ),
              if (icon != null)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 16, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AwText.s(
                valueFontSize,
                weight: FontWeight.w900,
                color: Colors.white,
                height: 1.0,
                letterSpacingEm: -0.025,
              ),
            ),
          ),
          if (subtle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtle!,
              style: AwText.s(
                11,
                color: Colors.white.withValues(alpha: 0.80),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Exact port of `CHART_PALETTE` and `<Donut>` from `src/components/app-portal/report/shared.tsx`.
class AwDonutChart extends StatelessWidget {
  static const List<Color> chartPalette = [
    Color(0xFF004F71),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFA855F7),
    Color(0xFFEF4444),
    Color(0xFF14B8A6),
    Color(0xFFF43F5E),
  ];

  final List<({String label, double value})> data;

  const AwDonutChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final total = data.fold<double>(0, (s, d) => s + d.value);
    final safeTotal = total <= 0 ? 1.0 : total;

    return Row(
      children: [
        SizedBox(
          width: 100,
          height: 100,
          child: CustomPaint(
            painter: _DonutPainter(
              data: data,
              total: safeTotal,
              trackColor: t.secondary,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < math.min(6, data.length); i++)
                Padding(
                  padding: EdgeInsets.only(bottom: i < math.min(6, data.length) - 1 ? 6 : 0),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: chartPalette[i % chartPalette.length],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          data[i].label,
                          overflow: TextOverflow.ellipsis,
                          style: AwText.s(12, color: t.text),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${((data[i].value / safeTotal) * 100).toStringAsFixed(1)}%',
                        style: AwText.s(12, weight: FontWeight.w600, color: t.text),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<({String label, double value})> data;
  final double total;
  final Color trackColor;

  _DonutPainter({
    required this.data,
    required this.total,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = size.width * (4 / 36);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    double startAngle = -math.pi / 2;
    for (int i = 0; i < data.length; i++) {
      final sweep = (data[i].value / total) * 2 * math.pi;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = AwDonutChart.chartPalette[i % AwDonutChart.chartPalette.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}

/// Exact port of `<RiskBar>` from `src/components/app-portal/report/shared.tsx`.
class AwRiskBar extends StatelessWidget {
  final List<({String label, double value})> data;
  final String lowLabel;
  final String mediumLabel;
  final String highLabel;

  const AwRiskBar({
    super.key,
    required this.data,
    this.lowLabel = 'Low',
    this.mediumLabel = 'Medium',
    this.highLabel = 'High',
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final total = data.fold<double>(0, (s, d) => s + d.value);
    final safeTotal = total <= 0 ? 1.0 : total;

    double valFor(String key) {
      for (final d in data) {
        if (d.label.toLowerCase() == key) return d.value;
      }
      return 0;
    }

    final segments = [
      (key: 'low', label: lowLabel, color: const Color(0xFF10B981), pct: (valFor('low') / safeTotal) * 100),
      (key: 'medium', label: mediumLabel, color: const Color(0xFFF59E0B), pct: (valFor('medium') / safeTotal) * 100),
      (key: 'high', label: highLabel, color: const Color(0xFFEF4444), pct: (valFor('high') / safeTotal) * 100),
    ];

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 28, // h-7
            color: t.secondary,
            child: Row(
              children: [
                for (final seg in segments)
                  if (seg.pct > 0)
                    Expanded(
                      flex: (seg.pct * 10).round().clamp(1, 1000),
                      child: Container(
                        color: seg.color,
                        alignment: Alignment.center,
                        child: seg.pct >= 10
                            ? Text(
                                '${seg.pct.toStringAsFixed(0)}%',
                                style: AwText.s(10, weight: FontWeight.w700, color: Colors.white),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < segments.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: segments[i].color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        segments[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AwText.s(11, color: t.textMuted),
                      ),
                    ),
                    const SizedBox(width: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${segments[i].pct.toStringAsFixed(1)}%',
                        style: AwText.s(11, weight: FontWeight.w600, color: t.text),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Exact port of `<PerformanceChart>` from `src/components/app-portal/report/shared.tsx`.
class AwPerformanceChart extends StatefulWidget {
  final List<({String date, double value})> series;
  final List<({String date, double value})>? series2;
  final String? seriesLabel;
  final String? series2Label;
  final Color? series2Color;
  final bool isLoading;
  final bool isEmpty;
  final String Function(double) fmt;
  final String title;
  final Widget? headerBadge;

  const AwPerformanceChart({
    super.key,
    required this.series,
    this.series2,
    this.seriesLabel,
    this.series2Label,
    this.series2Color,
    this.isLoading = false,
    this.isEmpty = false,
    required this.fmt,
    this.title = 'Wealth Growth',
    this.headerBadge,
  });

  @override
  State<AwPerformanceChart> createState() => _AwPerformanceChartState();
}

class _AwPerformanceChartState extends State<AwPerformanceChart> {
  int? _hoverIndex;

  String _formatHoverDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final dt = DateTime.tryParse(trimmed);
    if (dt == null) return trimmed;
    return DateFormat('MMM d, yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final hasSeries2 = widget.series2 != null &&
        widget.series2!.length == widget.series.length &&
        widget.series.length >= 2;
    final effectiveSeries2Color = widget.series2Color ?? t.textMuted;

    double deltaPct = 0;
    if (widget.series.length >= 2) {
      final firstVal = widget.series.first.value;
      final baseline = firstVal > 0
          ? firstVal
          : (widget.series.where((p) => p.value > 0).firstOrNull?.value ?? 0.0);
      if (baseline > 0) {
        deltaPct = ((widget.series.last.value - baseline) / baseline) * 100;
      }
    }
    final up = deltaPct >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.title,
              style: AwText.s(14, weight: FontWeight.w600, color: t.primaryFgAccent),
            ),
            if (widget.headerBadge != null)
              widget.headerBadge!
            else if (widget.series.length >= 2)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (up ? Tw.emerald500 : Tw.rose500).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${up ? "▲" : "▼"} ${deltaPct.abs().toStringAsFixed(2)}%',
                  style: AwText.s(
                    11,
                    weight: FontWeight.w600,
                    color: up ? Tw.emerald600 : Tw.rose600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.isLoading)
          Container(
            height: 158,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                colors: [
                  t.primary.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
              ),
            ),
          )
        else if (widget.isEmpty || widget.series.length < 2)
          Container(
            height: 158,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                colors: [
                  t.primary.withValues(alpha: 0.06),
                  Colors.transparent,
                ],
              ),
            ),
            child: Text(
              'Performance history will appear once your products report values.',
              textAlign: TextAlign.center,
              style: AwText.s(11, color: t.textMuted),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                onPanDown: (d) => _updateHover(d.localPosition.dx, constraints.maxWidth),
                onPanUpdate: (d) => _updateHover(d.localPosition.dx, constraints.maxWidth),
                onPanEnd: (_) => setState(() => _hoverIndex = null),
                onTapUp: (_) => setState(() => _hoverIndex = null),
                child: SizedBox(
                  height: 158,
                  width: double.infinity,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _PerformanceChartPainter(
                            series: widget.series,
                            series2: hasSeries2 ? widget.series2 : null,
                            primaryColor: t.primaryFgAccent,
                            secondaryColor: effectiveSeries2Color,
                            borderColor: t.border,
                            hoverIndex: _hoverIndex,
                          ),
                        ),
                      ),
                      if (_hoverIndex != null &&
                          _hoverIndex! >= 0 &&
                          _hoverIndex! < widget.series.length) ...[
                        Positioned(
                          left: ((_hoverIndex! / (widget.series.length - 1)) *
                                  math.max(0.0, constraints.maxWidth - 140))
                              .clamp(0.0, math.max(0.0, constraints.maxWidth - 140)),
                          top: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: t.primary,
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${widget.seriesLabel ?? "Balance"}: ${widget.fmt(widget.series[_hoverIndex!].value)}',
                                  style: AwText.s(10, weight: FontWeight.w600, color: Colors.white),
                                ),
                                if (hasSeries2)
                                  Text(
                                    '${widget.series2Label ?? "Contributions"}: ${widget.fmt(widget.series2![_hoverIndex!].value)}',
                                    style: AwText.s(
                                      10,
                                      weight: FontWeight.w600,
                                      color: widget.series2Color != null
                                          ? const Color(0xFFFDE68A)
                                          : Colors.white.withValues(alpha: 0.9),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          left: ((8.0 +
                                      (_hoverIndex! / (widget.series.length - 1)) *
                                          math.max(0.0, constraints.maxWidth - 16.0)) -
                                  48.0)
                              .clamp(0.0, math.max(0.0, constraints.maxWidth - 96.0)),
                          width: 96.0,
                          child: Align(
                            alignment: Alignment.center,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: t.primary,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _formatHoverDate(widget.series[_hoverIndex!].date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AwText.s(
                                  9,
                                  weight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        if (hasSeries2) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 2, color: t.primary),
                  const SizedBox(width: 6),
                  Text(
                    widget.seriesLabel ?? 'Projected Balance',
                    style: AwText.s(11, color: t.textMuted),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 2, color: effectiveSeries2Color),
                  const SizedBox(width: 6),
                  Text(
                    widget.series2Label ?? 'Projected Contributions',
                    style: AwText.s(11, color: t.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _updateHover(double dx, double width) {
    if (widget.series.length < 2 || width <= 0) return;
    final ratio = (dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (widget.series.length - 1)).round();
    if (_hoverIndex != idx) {
      setState(() => _hoverIndex = idx);
    }
  }
}

class _PerformanceChartPainter extends CustomPainter {
  final List<({String date, double value})> series;
  final List<({String date, double value})>? series2;
  final Color primaryColor;
  final Color secondaryColor;
  final Color borderColor;
  final int? hoverIndex;

  _PerformanceChartPainter({
    required this.series,
    this.series2,
    required this.primaryColor,
    required this.secondaryColor,
    required this.borderColor,
    this.hoverIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 8.0;
    const padTop = 14.0;
    const padBottom = 22.0;
    final innerW = size.width - padX * 2;
    final innerH = size.height - padTop - padBottom;

    final allValues = [
      ...series.map((e) => e.value),
      if (series2 != null) ...series2!.map((e) => e.value),
    ];
    final minVal = allValues.reduce(math.min);
    final maxVal = allValues.reduce(math.max);
    final range = (maxVal - minVal) <= 0 ? 1.0 : (maxVal - minVal);

    // Horizontal dashed grid lines at 0.25, 0.5, 0.75
    final gridPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 0.8;
    for (final r in [0.25, 0.5, 0.75]) {
      final y = padTop + r * innerH;
      double x = padX;
      while (x < size.width - padX) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width - padX), y), gridPaint);
        x += 8;
      }
    }

    List<Offset> toPoints(List<({String date, double value})> s) {
      return List.generate(s.length, (i) {
        final x = padX + (i / (s.length - 1)) * innerW;
        final y = padTop + (1 - (s[i].value - minVal) / range) * innerH;
        return Offset(x, y);
      });
    }

    Path buildSmoothPath(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        final prev = pts[i - 1];
        final curr = pts[i];
        final cx = (prev.dx + curr.dx) / 2;
        path.cubicTo(cx, prev.dy, cx, curr.dy, curr.dx, curr.dy);
      }
      return path;
    }

    final pts1 = toPoints(series);
    final linePath1 = buildSmoothPath(pts1);

    final areaPath = Path.from(linePath1)
      ..lineTo(pts1.last.dx, size.height - padBottom)
      ..lineTo(pts1.first.dx, size.height - padBottom)
      ..close();

    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(0, size.height - padBottom),
        [
          primaryColor.withValues(alpha: 0.28),
          primaryColor.withValues(alpha: 0.0),
        ],
      );
    canvas.drawPath(areaPath, fillPaint);

    final stroke1 = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath1, stroke1);

    List<Offset>? pts2;
    if (series2 != null && series2!.length == series.length) {
      pts2 = toPoints(series2!);
      final stroke2 = Paint()
        ..color = secondaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(buildSmoothPath(pts2), stroke2);
    }

    if (hoverIndex != null && hoverIndex! >= 0 && hoverIndex! < pts1.length) {
      final hp = pts1[hoverIndex!];
      canvas.drawLine(
        Offset(hp.dx, padTop),
        Offset(hp.dx, size.height - padBottom),
        Paint()
          ..color = primaryColor.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      if (pts2 != null && hoverIndex! < pts2.length) {
        final hp2 = pts2[hoverIndex!];
        canvas.drawCircle(hp2, 3.5, Paint()..color = Colors.white);
        canvas.drawCircle(hp2, 2.5, Paint()..color = secondaryColor);
      }
      canvas.drawCircle(hp, 4, Paint()..color = Colors.white);
      canvas.drawCircle(hp, 3, Paint()..color = primaryColor);
    }
  }

  @override
  bool shouldRepaint(covariant _PerformanceChartPainter oldDelegate) => true;
}

/// Resolves Lucide icon names stored in `goal_categories.icon` (e.g. `shield-check`,
/// `sunset`, `rocket`, `graduation-cap`, `wallet`, `car`, `home`, `briefcase`, etc.).
IconData resolveAwCategoryIcon(String? iconName) {
  if (iconName == null || iconName.trim().isEmpty) return LucideIcons.target;
  switch (iconName.trim().toLowerCase()) {
    case 'wallet':
      return LucideIcons.wallet;
    case 'car':
      return LucideIcons.car;
    case 'baby':
      return LucideIcons.baby;
    case 'book':
    case 'book-open':
      return LucideIcons.bookOpen;
    case 'shield':
      return LucideIcons.shield;
    case 'shield-check':
    case 'shieldcheck':
      return LucideIcons.shieldCheck;
    case 'laptop':
      return LucideIcons.laptop;
    case 'gift':
      return LucideIcons.gift;
    case 'home':
    case 'house':
      return LucideIcons.house;
    case 'briefcase':
      return LucideIcons.briefcase;
    case 'plane':
      return LucideIcons.plane;
    case 'rocket':
      return LucideIcons.rocket;
    case 'sunset':
      return LucideIcons.sunset;
    case 'graduation-cap':
    case 'graduationcap':
      return LucideIcons.graduationCap;
    case 'piggy-bank':
    case 'piggybank':
      return LucideIcons.piggyBank;
    case 'trending-up':
    case 'trendingup':
      return LucideIcons.trendingUp;
    default:
      return LucideIcons.target;
  }
}

/// Exact port of `<SectionHeader>` in `src/components/app-portal/ui/primitives.tsx`.
class AwSectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const AwSectionHeader({
    super.key,
    required this.title,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: AwText.s(
              14,
              weight: FontWeight.w700,
              color: t.text,
              letterSpacingEm: -0.015,
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Ultra-Modern High-Contrast Action Button with optimal Light & Dark mode viewing.
/// Features vibrant gradients, crisp typography, and loading states.
class AwButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isPrimary;
  final bool isLoading;
  final double? width;
  final double height;
  final Color? customBackground;
  final Color? customForeground;

  const AwButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.width,
    this.height = 50,
    this.customBackground,
    this.customForeground,
  }) : isPrimary = true;

  const AwButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.width,
    this.height = 50,
    this.customBackground,
    this.customForeground,
  }) : isPrimary = false;

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final isDark = t.isDark;

    if (isPrimary) {
      final gradient = LinearGradient(
        colors: isDark
            ? const [Color(0xFF0284C7), Color(0xFF0369A1)]
            : [t.primary, t.primaryDeep],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

      final shadowColor = isDark
          ? const Color(0xFF0284C7).withValues(alpha: 0.35)
          : t.primary.withValues(alpha: 0.28);

      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: onPressed != null ? gradient : null,
          color: onPressed == null
              ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1))
              : null,
          borderRadius: BorderRadius.circular(14),
          boxShadow: onPressed != null
              ? [
                  BoxShadow(
                    color: shadowColor,
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: isLoading ? null : onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: width != null ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (isLoading) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AwText.s(
                        14,
                        weight: FontWeight.w700,
                        color: onPressed == null
                            ? (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8))
                            : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final bgColor = isDark ? t.surface2 : Colors.white;
      final borderColor = isDark ? t.border.withValues(alpha: 0.85) : t.border;
      final textColor = isDark ? Colors.white : t.primary;
      final iconColor = isDark ? t.primaryFgAccent : t.primary;

      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: customBackground ?? bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: isLoading ? null : onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: width != null ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: iconColor),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AwText.s(
                        14,
                        weight: FontWeight.w600,
                        color: customForeground ?? textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }
}



