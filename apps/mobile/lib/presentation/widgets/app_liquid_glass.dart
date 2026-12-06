import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Latar kedalaman langit halus untuk area dalam aplikasi desktop (`>= 1024px`)
/// yang mendukung Light Mode (`#F0F9FF` → `#E0F2FE`) maupun Dark Mode (`#041E30` → `#082F49`)
/// sehingga panel chrome Liquid Glass memiliki atmosfer lembut di belakangnya.
class AppAtmosphericSkyBackdrop extends StatelessWidget {
  final Widget child;

  const AppAtmosphericSkyBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.55, 1.0],
          colors: isDark
              ? const [
                  AppTheme.backgroundDark,
                  Color(0xFF06263D),
                  AppTheme.surfaceDark,
                ]
              : const [
                  AppTheme.background,
                  AppTheme.surfaceSky,
                  Color(0xFFD6EEFD),
                ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _WorkspaceAmbientGlowPainter(isDark: isDark),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _WorkspaceAmbientGlowPainter extends CustomPainter {
  final bool isDark;

  const _WorkspaceAmbientGlowPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final topGlowCenter = Offset(size.width * 0.82, size.height * 0.12);
    final topGlowRadius = math.max(size.width * 0.34, 280.0);
    final topPaint = Paint()
      ..shader = RadialGradient(
        colors: isDark
            ? [
                AppTheme.primary.withValues(alpha: 0.14),
                AppTheme.backgroundDark.withValues(alpha: 0.0),
              ]
            : [
                AppTheme.primary.withValues(alpha: 0.14),
                AppTheme.background.withValues(alpha: 0.0),
              ],
      ).createShader(
        Rect.fromCircle(center: topGlowCenter, radius: topGlowRadius),
      );
    canvas.drawCircle(topGlowCenter, topGlowRadius, topPaint);

    final bottomGlowCenter = Offset(size.width * 0.14, size.height * 0.86);
    final bottomGlowRadius = math.max(size.width * 0.28, 240.0);
    final bottomPaint = Paint()
      ..shader = RadialGradient(
        colors: isDark
            ? [
                AppTheme.primaryStrong.withValues(alpha: 0.22),
                AppTheme.backgroundDark.withValues(alpha: 0.0),
              ]
            : [
                Colors.white.withValues(alpha: 0.65),
                AppTheme.surfaceSky.withValues(alpha: 0.0),
              ],
      ).createShader(
        Rect.fromCircle(center: bottomGlowCenter, radius: bottomGlowRadius),
      );
    canvas.drawCircle(bottomGlowCenter, bottomGlowRadius, bottomPaint);
  }

  @override
  bool shouldRepaint(covariant _WorkspaceAmbientGlowPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Panel chrome **Liquid Glass** adaptif (Light & Dark Mode) tanpa `BackdropFilter` berat.
///
/// Dirancang khusus untuk floating chrome di bagian dalam aplikasi web:
/// `DesktopSubpageHeader`, header workspace `DashboardScreen`, `ActiveClassSwitcher`,
/// serta modal dialog (`opaqueDialog: true` menggunakan tint lebih pekat & kontras tinggi).
class AppLiquidGlassPanel extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool isSelected;
  final bool enableGlow;
  final bool opaqueDialog;
  final bool interactive;
  final VoidCallback? onTap;

  const AppLiquidGlassPanel({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = AppTheme.radiusGlass,
    this.isSelected = false,
    this.enableGlow = false,
    this.opaqueDialog = false,
    this.interactive = false,
    this.onTap,
  });

  @override
  State<AppLiquidGlassPanel> createState() => _AppLiquidGlassPanelState();
}

class _AppLiquidGlassPanelState extends State<AppLiquidGlassPanel> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final canInteract = widget.interactive || widget.onTap != null;
    final highlighted =
        widget.isSelected || (_hovered && canInteract) || _focused;

    final List<Color> gradientColors;
    if (isDark) {
      final topAlpha = disableAnimations
          ? 0.98
          : (widget.opaqueDialog ? 0.96 : (highlighted ? 0.90 : 0.84));
      final bottomAlpha = disableAnimations
          ? 0.96
          : (widget.opaqueDialog ? 0.94 : (highlighted ? 0.82 : 0.74));
      gradientColors = [
        AppTheme.glassSurfaceDark.withValues(alpha: topAlpha),
        AppTheme.surfaceDark.withValues(alpha: bottomAlpha),
      ];
    } else {
      final topAlpha = disableAnimations
          ? 0.98
          : (widget.opaqueDialog ? 0.96 : (highlighted ? 0.92 : 0.86));
      final bottomAlpha = disableAnimations
          ? 0.94
          : (widget.opaqueDialog ? 0.90 : (highlighted ? 0.78 : 0.68));
      gradientColors = [
        Colors.white.withValues(alpha: topAlpha),
        AppTheme.surfaceSky.withValues(alpha: bottomAlpha),
      ];
    }

    final Color rimColor;
    if (isDark) {
      rimColor = highlighted
          ? AppTheme.rimHighlightDark.withValues(alpha: 0.90)
          : AppTheme.rimHighlightDark.withValues(
              alpha: widget.opaqueDialog ? 0.46 : 0.34,
            );
    } else {
      rimColor = highlighted
          ? AppTheme.primary.withValues(alpha: 0.90)
          : AppTheme.primaryStrong.withValues(
              alpha: widget.opaqueDialog ? 0.40 : 0.30,
            );
    }

    final shadows = <BoxShadow>[
      BoxShadow(
        color: isDark
            ? Colors.black.withValues(alpha: widget.opaqueDialog ? 0.46 : 0.28)
            : AppTheme.textPrimary.withValues(
                alpha: widget.opaqueDialog ? 0.14 : 0.08,
              ),
        blurRadius: widget.opaqueDialog ? 30 : (highlighted ? 22 : 16),
        spreadRadius: -2,
        offset: Offset(0, widget.opaqueDialog ? 12 : 6),
      ),
      if (widget.enableGlow || highlighted)
        BoxShadow(
          color: AppTheme.primary.withValues(
            alpha: isDark ? 0.20 : 0.14,
          ),
          blurRadius: 18,
          spreadRadius: -3,
          offset: const Offset(0, 4),
        ),
    ];

    Widget panel = AnimatedContainer(
      margin: widget.margin,
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(
        0,
        (!disableAnimations && _hovered && canInteract) ? -2.0 : 0.0,
        0,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : AppTheme.surface,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        boxShadow: shadows,
      ),
      child: CustomPaint(
        foregroundPainter: _AppSpecularRimPainter(
          borderRadius: widget.borderRadius,
          rimColor: rimColor,
          isDark: isDark,
          focused: _focused,
          highlighted: highlighted,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: widget.padding != null
              ? Padding(padding: widget.padding!, child: widget.child)
              : widget.child,
        ),
      ),
    );

    if (widget.onTap != null) {
      panel = FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: panel,
        ),
      );
    } else if (canInteract) {
      panel = MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: panel,
      );
    }

    return panel;
  }
}

class _AppSpecularRimPainter extends CustomPainter {
  final double borderRadius;
  final Color rimColor;
  final bool isDark;
  final bool focused;
  final bool highlighted;

  const _AppSpecularRimPainter({
    required this.borderRadius,
    required this.rimColor,
    required this.isDark,
    required this.focused,
    required this.highlighted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final radius = math.min(
      borderRadius,
      math.min(size.width, size.height) / 2,
    );

    // Inner top specular highlight
    final innerRect = rect.deflate(1.2);
    if (innerRect.width > 0 && innerRect.height > 0) {
      final innerRRect = RRect.fromRectAndRadius(
        innerRect,
        Radius.circular(math.max(0.0, radius - 1.2)),
      );
      final topShineColor = isDark ? AppTheme.primarySoft : Colors.white;
      final topShineAlpha =
          isDark ? (highlighted ? 0.42 : 0.28) : (highlighted ? 0.94 : 0.84);

      final specularPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.35, 1.0],
          colors: [
            topShineColor.withValues(alpha: topShineAlpha),
            topShineColor.withValues(alpha: topShineAlpha * 0.25),
            topShineColor.withValues(alpha: 0.0),
          ],
        ).createShader(innerRect);
      canvas.drawRRect(innerRRect, specularPaint);
    }

    // Outer 1px rim border
    final outerRect = rect.deflate(0.5);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(math.max(0.0, radius - 0.5)),
    );
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlighted ? 1.25 : 1.0
      ..color = rimColor;
    canvas.drawRRect(outerRRect, borderPaint);

    // Focus-visible ring
    if (focused) {
      final focusRRect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      final focusPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = isDark ? AppTheme.rimHighlightDark : AppTheme.primaryStrong;
      canvas.drawRRect(focusRRect, focusPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AppSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.isDark != isDark ||
        oldDelegate.focused != focused ||
        oldDelegate.highlighted != highlighted;
  }
}

/// Tombol kapsul refraktif **Liquid Glass** (Primary maupun Secondary)
/// untuk aksi utama di dalam workspace web (`Buat Kelas`, `Gabung Kelas`, `Kembali`, dll.)
/// dengan focus-visible ring jelas serta dukungan Light & Dark Mode.
class AppLiquidGlassButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const AppLiquidGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isPrimary = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.fontSize = 13.5,
  });

  @override
  State<AppLiquidGlassButton> createState() => _AppLiquidGlassButtonState();
}

class _AppLiquidGlassButtonState extends State<AppLiquidGlassButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final enabled = widget.onPressed != null;
    final dy = (!disableAnimations && enabled && _hovered)
        ? (_pressed ? 0.5 : -1.5)
        : 0.0;

    final Color fgColor = widget.isPrimary
        ? Colors.white
        : context.textPrimaryColor;

    final BoxDecoration decoration;
    if (widget.isPrimary) {
      decoration = BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.45, 1.0],
          colors: !enabled
              ? [Colors.grey.shade400, Colors.grey.shade500, Colors.grey.shade600]
              : (_hovered
                  ? const [
                      AppTheme.primaryLight,
                      AppTheme.primary,
                      AppTheme.primaryStrong,
                    ]
                  : const [
                      AppTheme.primary,
                      AppTheme.secondary,
                      AppTheme.primaryStrong,
                    ]),
        ),
        border: Border.all(
          color: _focused
              ? (isDark ? Colors.white : AppTheme.textPrimary)
              : Colors.white.withValues(alpha: _hovered ? 0.72 : 0.42),
          width: _focused ? 2.0 : 1.0,
        ),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: AppTheme.primary.withValues(
                    alpha: _hovered ? 0.34 : 0.22,
                  ),
                  blurRadius: _hovered ? 18 : 14,
                  spreadRadius: -2,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      );
    } else {
      decoration = BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  AppTheme.glassSurfaceDark.withValues(
                    alpha: _hovered ? 0.95 : 0.85,
                  ),
                  AppTheme.surfaceDark.withValues(
                    alpha: _hovered ? 0.88 : 0.76,
                  ),
                ]
              : [
                  Colors.white.withValues(alpha: _hovered ? 0.96 : 0.88),
                  AppTheme.surfaceSky.withValues(
                    alpha: _hovered ? 0.82 : 0.68,
                  ),
                ],
        ),
        border: Border.all(
          color: _focused
              ? context.strongBorderColor
              : (_hovered
                  ? AppTheme.primary
                  : context.strongBorderColor.withValues(alpha: 0.34)),
          width: _focused ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.24)
                : AppTheme.textPrimary.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, dy, 0),
            constraints: const BoxConstraints(minHeight: 40),
            padding: widget.padding,
            decoration: decoration,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: 17,
                    color: widget.isPrimary
                        ? Colors.white
                        : context.primaryAccent,
                  ),
                  const SizedBox(width: AppTheme.spaceSm),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontFamilyFallback: AppTheme.fontFamilyFallback,
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                      letterSpacing: 0,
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
