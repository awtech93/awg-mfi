import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/app_branding.dart';

/// Native port of the web `/app` portal design tokens (`src/styles/app-portal.css`,
/// scoped to `.aw-portal`). Every value below mirrors the CSS custom property of
/// the same name so native screens render pixel-identical to the React portal.
///
/// The partner primary colour is hard-coded at compile time via
/// [FiPartnerBranding.active]; no database query is involved.
@immutable
class AwTokens extends ThemeExtension<AwTokens> {
  final Color primary; // --aw-primary
  final Color primaryForeground; // --aw-primary-foreground
  final Color primaryDeep; // --aw-primary-deep
  final Color primaryFgAccent; // --aw-primary-fg-accent
  final Color secondary; // --aw-secondary
  final Color accent; // --aw-accent
  final Color bg; // --aw-bg
  final Color surface; // --aw-surface
  final Color surface2; // --aw-surface-2
  final Color text; // --aw-text
  final Color textMuted; // --aw-text-muted
  final Color border; // --aw-border
  final Color success; // --aw-success
  final Color danger; // --aw-danger
  final Color warning; // --aw-warning
  final Color info; // --aw-info
  final double radius; // --aw-radius
  final bool isDark;

  const AwTokens({
    required this.primary,
    required this.primaryForeground,
    required this.primaryDeep,
    required this.primaryFgAccent,
    required this.secondary,
    required this.accent,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.success,
    required this.danger,
    required this.warning,
    required this.info,
    required this.radius,
    required this.isDark,
  });

  static Color hsl(double h, double s, double l, [double a = 1]) =>
      HSLColor.fromAHSL(a, h, s / 100, l / 100).toColor();

  /// Derives `--aw-primary-deep` (lightness −7 pts, as 22% → 15% on the web).
  static Color _deepen(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - 0.07).clamp(0.0, 1.0)).toColor();
  }

  factory AwTokens.light() {
    final primary = FiPartnerBranding.active.primaryColor;
    return AwTokens(
      primary: primary,
      primaryForeground: Colors.white,
      primaryDeep: _deepen(primary),
      primaryFgAccent: primary,
      secondary: const Color(0xFFE7F0F5),
      accent: hsl(197, 75, 78),
      bg: const Color(0xFFF4F8FB),
      surface: Colors.white,
      surface2: const Color(0xFFEEF5F9),
      text: const Color(0xFF062C39),
      textMuted: const Color(0xFF4B6474),
      border: const Color(0xFFDCE8F0),
      success: hsl(152, 60, 36),
      danger: hsl(0, 72, 51),
      warning: hsl(38, 92, 50),
      info: hsl(197, 89, 42),
      radius: 20,
      isDark: false,
    );
  }

  factory AwTokens.dark() {
    final primary = FiPartnerBranding.active.primaryColor;
    return AwTokens(
      primary: primary,
      primaryForeground: Colors.white,
      primaryDeep: _deepen(primary),
      primaryFgAccent: const Color(0xFF7DD3FC),
      secondary: const Color(0xFF1A2F42),
      accent: hsl(197, 75, 78),
      bg: const Color(0xFF07111A),
      surface: const Color(0xFF0E1B28),
      surface2: const Color(0xFF142536),
      text: const Color(0xFFF4F9FC),
      textMuted: const Color(0xFF94AFC0),
      border: const Color(0xFF1E3448),
      success: hsl(152, 60, 42),
      danger: hsl(0, 72, 56),
      warning: hsl(38, 92, 54),
      info: hsl(197, 89, 52),
      radius: 20,
      isDark: true,
    );
  }

  @override
  AwTokens copyWith() => this;

  @override
  AwTokens lerp(ThemeExtension<AwTokens>? other, double t) =>
      t < 0.5 ? this : (other as AwTokens? ?? this);

  List<BoxShadow> get cardShadow => isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 22,
            spreadRadius: -8,
            offset: const Offset(0, 10),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF0A4D64).withValues(alpha: 0.08),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 8),
          ),
        ];
}

typedef AwThemeTokens = AwTokens;

extension AwTokensX on BuildContext {
  AwTokens get aw =>
      Theme.of(this).extension<AwTokens>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AwTokens.dark()
          : AwTokens.light());
}

/// Tailwind-equivalent palette constants used by the web portal.
class Tw {
  static const emerald100 = Color(0xFFD1FAE5);
  static const emerald500 = Color(0xFF10B981);
  static const emerald600 = Color(0xFF059669);
  static const emerald700 = Color(0xFF047857);
  static const amber50 = Color(0xFFFFFBEB);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber200 = Color(0xFFFDE68A);
  static const amber500 = Color(0xFFF59E0B);
  static const amber700 = Color(0xFFB45309);
  static const amber800 = Color(0xFF92400E);
  static const rose100 = Color(0xFFFFE4E6);
  static const rose500 = Color(0xFFF43F5E);
  static const rose600 = Color(0xFFE11D48);
  static const rose700 = Color(0xFFBE123C);
  static const red500 = Color(0xFFEF4444);
  static const slate800 = Color(0xFF1E293B);
  static const slate600 = Color(0xFF475569);
}

/// Text style helper reproducing the portal typography:
/// `"Plus Jakarta Sans"`, tabular numerals, antialiased.
/// Sizes follow Tailwind (xs 12/16, sm 14/20, base 16/24, lg 18/28,
/// xl 20/28, 2xl 24/32, 4xl 36/40).
class AwText {
  static TextStyle s(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double letterSpacingEm = 0,
    double? letterSpacing,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height ?? _lineHeight(size),
      letterSpacing: letterSpacing ?? (letterSpacingEm * size),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static double _lineHeight(double size) {
    if (size <= 12) return 16 / 12;
    if (size <= 14) return 20 / 14;
    if (size <= 16) return 24 / 16;
    if (size <= 18) return 28 / 18;
    if (size <= 20) return 28 / 20;
    if (size <= 24) return 32 / 24;
    if (size <= 30) return 36 / 30;
    if (size <= 36) return 40 / 36;
    return 1.0;
  }
}

