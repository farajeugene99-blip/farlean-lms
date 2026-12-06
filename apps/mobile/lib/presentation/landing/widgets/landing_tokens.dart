import 'dart:async';
import 'package:flutter/material.dart';
import '../../widgets/responsive_container.dart';
import 'liquid_glass_surface.dart';

export 'liquid_glass_surface.dart';

/// Token desain resmi **farlean-lms Design System** (`design.md`):
/// - **Color Direction:** Sky (`#0EA5E9` / `#075985` / `#BAE6FD` / `#E0F2FE` / `#082F49`)
/// - **Typography:** Condensed UI (`Roboto Condensed`, `Arial Narrow`, `sans-serif`, weights `300/400/500/700`, default `500`)
/// - **Style System:** Liquid Glass (floating refractive material, specular rim, pill controls)
class LandingTokens {
  LandingTokens._();

  // ─── Brand & Surface Colors (design.md) ───────────────────
  static const Color primary = Color(0xFF0EA5E9);
  static const Color primaryStrong = Color(0xFF075985);
  static const Color primarySoft = Color(0xFFBAE6FD);
  static const Color accent = Color(0xFF0EA5E9);

  static const Color surface = Color(0xFFE0F2FE);
  static const Color surfaceMuted = Color(0xFFBAE6FD);
  static const Color skyLightest = Color(0xFFF0F9FF);
  static const Color solidTint = Color(0xFFF7FCFF);

  // ─── Text & Border Colors (WCAG 2.2 AA Checked) ───────────
  static const Color text = Color(0xFF082F49);
  static const Color border = Color(0xFF075985);

  /// Alias semantik agar komponen selalu terbaca tajam di atas permukaan kaca Sky.
  static const Color textPrimary = text;
  static const Color textSecondary = Color(0xFF0B3F60);
  static const Color textMuted = primaryStrong;

  // ─── Semantic Feedback Colors (design.md) ─────────────────
  static const Color success = Color(0xFF16A34A);
  static const Color successStrong = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFDCFCE7);

  static const Color warning = Color(0xFFD97706);
  static const Color warningStrong = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3C7);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEE2E2);

  // ─── Typography (Roboto Condensed, weights 300/400/500/700) ─
  static const String fontFamily = 'Roboto Condensed';
  static const List<String> fontFamilyFallback = [
    'Arial Narrow',
    'sans-serif',
  ];

  static const String monoFamily = 'Consolas';
  static const List<String> monoFamilyFallback = [
    'ui-monospace',
    'SFMono-Regular',
    'Menlo',
    'Monaco',
    'monospace',
  ];

  /// Helper tipografi Condensed UI sesuai `design.md` (default weight `w500`, `letterSpacing: 0`).
  static TextStyle style({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w500,
    Color color = text,
    double? height,
    double letterSpacing = 0,
    FontStyle? fontStyle,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontStyle: fontStyle,
    );
  }

  /// Helper tipografi monospace untuk kode/format soal Aiken.
  static TextStyle monoStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color color = text,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: monoFamilyFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: 0,
    );
  }

  // ─── Spacing Scale (4/8/12/16/24/32/48) ───────────────────
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double spaceXxl = 32;
  static const double spaceSection = 48;

  // ─── Radius Scale (4/8/12 + Liquid Glass capsules & organic) ─
  static const double radiusSm = 4;
  static const double radiusMd = 8;
  static const double radiusLg = 12;
  static const double radiusGlass = 22;
  static const double radiusGlassHero = 26;
  static const double radiusPill = 999;

  // ─── Motion Durations (120ms / 180ms / 260ms) ─────────────
  static const Duration motionFast = Duration(milliseconds: 120);
  static const Duration motionNormal = Duration(milliseconds: 180);
  static const Duration motionSlow = Duration(milliseconds: 260);

  // ─── Shadows ──────────────────────────────────────────────
  static List<BoxShadow> get glassRimShadow => [
        BoxShadow(
          color: text.withValues(alpha: 0.08),
          blurRadius: 20,
          spreadRadius: -2,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> get elevatedHeroShadow => [
        BoxShadow(
          color: text.withValues(alpha: 0.12),
          blurRadius: 34,
          spreadRadius: -4,
          offset: const Offset(0, 16),
        ),
        BoxShadow(
          color: primary.withValues(alpha: 0.16),
          blurRadius: 20,
          spreadRadius: -2,
          offset: const Offset(0, 6),
        ),
      ];

  /// Membangun `ThemeData` khusus halaman landing dengan palet Sky,
  /// font `Roboto Condensed` (default weight `w500`), dan warna seleksi `#BAE6FD`.
  static ThemeData buildTheme(ThemeData base) {
    return base.copyWith(
      scaffoldBackgroundColor: surface,
      colorScheme: base.colorScheme.copyWith(
        primary: primary,
        onPrimary: Colors.white,
        secondary: primaryStrong,
        onSecondary: Colors.white,
        surface: surface,
        onSurface: text,
        error: danger,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        selectionColor: primarySoft,
        cursorColor: primaryStrong,
        selectionHandleColor: primary,
      ),
      dividerTheme: DividerThemeData(
        color: border.withValues(alpha: 0.20),
        thickness: 1,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        bodyColor: text,
        displayColor: text,
      ),
    );
  }
}

/// Pembatas lebar terpusat menggunakan [ResponsiveContainer.contentMaxWidth] (1160px)
/// dengan padding horizontal skala token (`16` / `24` / `32`).
class LandingContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const LandingContainer({
    super.key,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width >= 1024
        ? LandingTokens.spaceXxl
        : (width >= 600 ? LandingTokens.spaceXl : LandingTokens.spaceLg);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: ResponsiveContainer.contentMaxWidth,
        ),
        child: Padding(
          padding:
              padding ?? EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: child,
        ),
      ),
    );
  }
}

/// Header section standar dengan kapsul kaca refraktif, judul Condensed, dan subjudul kontras.
class LandingSectionHeader extends StatelessWidget {
  final String badge;
  final String title;
  final String subtitle;
  final IconData? badgeIcon;

  const LandingSectionHeader({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    this.badgeIcon,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 640;

    return Column(
      children: [
        LiquidGlassSurface(
          borderRadius: LandingTokens.radiusPill,
          padding: const EdgeInsets.symmetric(
            horizontal: LandingTokens.spaceLg,
            vertical: LandingTokens.spaceSm,
          ),
          highContrast: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                badgeIcon ?? Icons.auto_awesome_rounded,
                size: 14,
                color: LandingTokens.primaryStrong,
              ),
              const SizedBox(width: LandingTokens.spaceSm),
              Text(
                badge,
                style: LandingTokens.style(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: LandingTokens.primaryStrong,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: LandingTokens.spaceLg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: LandingTokens.style(
              fontSize: isMobile ? 28 : 36,
              fontWeight: FontWeight.w700,
              color: LandingTokens.text,
              height: 1.18,
            ),
          ),
        ),
        const SizedBox(height: LandingTokens.spaceMd),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: LandingTokens.style(
              fontSize: isMobile ? 15.5 : 17,
              fontWeight: FontWeight.w400,
              color: LandingTokens.textSecondary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

/// Entrance animation halus (`260ms`) yang menghormati [MediaQuery.disableAnimations]
/// dan memastikan konten selalu terlihat.
class LandingEntrance extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Offset beginOffset;

  const LandingEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.beginOffset = const Offset(0, 0.03),
  });

  @override
  State<LandingEntrance> createState() => _LandingEntranceState();
}

class _LandingEntranceState extends State<LandingEntrance> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations ||
          widget.delay == Duration.zero) {
        setState(() => _visible = true);
      } else {
        _timer = Timer(widget.delay, () {
          if (mounted) {
            setState(() => _visible = true);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final duration =
        disableAnimations ? Duration.zero : LandingTokens.motionSlow;
    final isVisible = disableAnimations || _visible;

    return AnimatedOpacity(
      opacity: isVisible ? 1.0 : 0.0,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: isVisible ? Offset.zero : widget.beginOffset,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
