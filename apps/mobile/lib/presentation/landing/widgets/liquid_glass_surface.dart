import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'landing_tokens.dart';

/// Kanvas dasar atmosferik Sky (`#F0F9FF` → `#E0F2FE` → `#BAE6FD`)
/// dengan pendaran cahaya radial `#0EA5E9` lembut dan kisi optik tipis
/// agar permukaan Liquid Glass di atasnya memiliki kedalaman untuk dibiaskan.
class AtmosphericSkyDepthField extends StatelessWidget {
  final double parallaxOffsetY;
  final double parallaxOffsetX;

  const AtmosphericSkyDepthField({
    super.key,
    this.parallaxOffsetY = 0.0,
    this.parallaxOffsetX = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final clampedX = parallaxOffsetX.clamp(-14.0, 14.0);
    final clampedY = parallaxOffsetY.clamp(-14.0, 14.0);

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.48, 1.0],
          colors: [
            LandingTokens.skyLightest,
            LandingTokens.surface,
            LandingTokens.surfaceMuted,
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Lapisan cahaya radial atmosferik yang bergeser mikro mengikuti scroll
          RepaintBoundary(
            child: Transform.translate(
              offset: Offset(clampedX, clampedY),
              child: const CustomPaint(
                painter: _SkyAtmosphereGlowPainter(),
                size: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkyAtmosphereGlowPainter extends CustomPainter {
  const _SkyAtmosphereGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Pendaran cahaya radial lembut di area Hero kanan-atas
    final heroGlowCenter = Offset(size.width * 0.76, size.height * 0.22);
    final heroGlowRadius = math.max(size.width * 0.42, 340.0);
    final heroPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          LandingTokens.primary.withValues(alpha: 0.20),
          LandingTokens.primarySoft.withValues(alpha: 0.14),
          LandingTokens.skyLightest.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(
        Rect.fromCircle(center: heroGlowCenter, radius: heroGlowRadius),
      );
    canvas.drawCircle(heroGlowCenter, heroGlowRadius, heroPaint);

    // Pendaran cahaya sekunder di sisi kiri-tengah
    final midGlowCenter = Offset(size.width * 0.16, size.height * 0.56);
    final midGlowRadius = math.max(size.width * 0.34, 280.0);
    final midPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.62),
          LandingTokens.primary.withValues(alpha: 0.10),
          LandingTokens.surface.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(
        Rect.fromCircle(center: midGlowCenter, radius: midGlowRadius),
      );
    canvas.drawCircle(midGlowCenter, midGlowRadius, midPaint);

    // Pendaran cahaya lembut di area bawah (mendukung CTA Banner)
    final bottomGlowCenter = Offset(size.width * 0.62, size.height * 0.88);
    final bottomGlowRadius = math.max(size.width * 0.38, 300.0);
    final bottomPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          LandingTokens.primary.withValues(alpha: 0.16),
          LandingTokens.surfaceMuted.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: bottomGlowCenter, radius: bottomGlowRadius),
      );
    canvas.drawCircle(bottomGlowCenter, bottomGlowRadius, bottomPaint);

    // Garis busur refraksi halus sebagai atmosfer sekunder di belakang konten
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: 0.42);
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.18),
      heroGlowRadius * 0.56,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SkyAtmosphereGlowPainter oldDelegate) => false;
}

/// Lensa cair organik lembut (`HeroLiquidLensBackdrop`) sebagai latar optik
/// di belakang mockup Hero — tidak pernah menutupi teks atau kontrol utama.
class HeroLiquidLensBackdrop extends StatelessWidget {
  final Widget child;
  final Offset spatialOffset;

  const HeroLiquidLensBackdrop({
    super.key,
    required this.child,
    this.spatialOffset = Offset.zero,
  });

  @override
  Widget build(BuildContext context) {
    final dx = spatialOffset.dx.clamp(-14.0, 14.0);
    final dy = spatialOffset.dy.clamp(-14.0, 14.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -20 + dy * 0.6,
          right: -16 + dx * 0.6,
          left: -12 - dx * 0.3,
          bottom: -18 - dy * 0.4,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _OrganicLiquidBlobPainter(),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _OrganicLiquidBlobPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final path = Path()
      ..moveTo(size.width * 0.16, size.height * 0.06)
      ..cubicTo(
        size.width * 0.48,
        -size.height * 0.04,
        size.width * 0.92,
        size.height * 0.02,
        size.width * 0.97,
        size.height * 0.34,
      )
      ..cubicTo(
        size.width * 1.03,
        size.height * 0.68,
        size.width * 0.88,
        size.height * 0.98,
        size.width * 0.54,
        size.height * 0.96,
      )
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.94,
        -size.width * 0.03,
        size.height * 0.72,
        size.width * 0.02,
        size.height * 0.38,
      )
      ..cubicTo(
        size.width * 0.05,
        size.height * 0.16,
        size.width * 0.08,
        size.height * 0.10,
        size.width * 0.16,
        size.height * 0.06,
      )
      ..close();

    // Pendaran luar lembut #0EA5E9
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.15, -0.2),
        radius: 0.85,
        colors: [
          LandingTokens.primary.withValues(alpha: 0.24),
          LandingTokens.primarySoft.withValues(alpha: 0.32),
          LandingTokens.surface.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.62, 1.0],
      ).createShader(rect);
    canvas.drawPath(path, glowPaint);

    // Isi lensa cair semi-transparan
    final lensFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.54),
          LandingTokens.surface.withValues(alpha: 0.46),
          LandingTokens.primarySoft.withValues(alpha: 0.38),
        ],
      ).createShader(rect);
    canvas.drawPath(path, lensFill);

    // Kilau tepi (rim lighting) pada siluet organik
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.88),
          LandingTokens.primary.withValues(alpha: 0.38),
          LandingTokens.primaryStrong.withValues(alpha: 0.14),
        ],
      ).createShader(rect);
    canvas.drawPath(path, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _OrganicLiquidBlobPainter oldDelegate) => false;
}

/// Komponen reusable **Liquid Glass** (60fps-friendly tanpa tumpukan `BackdropFilter` berat).
///
/// Memisahkan struktur material secara eksplisit sesuai `design.md`:
/// 1. **Rim Shadow & Ambient Glow Layer** (`#082F49` alpha `0.08` + opsional `#0EA5E9` glow)
/// 2. **Overlay & Refraction Tint Layer** (`#FFFFFF` alpha `0.78` → `#E0F2FE` alpha `0.58`, dengan fallback solid tajam)
/// 3. **Specular Rim & Inner Top Highlight Layer** (`1px` border `#075985` alpha `0.28` / `#0EA5E9` saat hover/aktif + inner top specular putih alpha `0.85`)
/// 4. **Foreground Content Layer** (konten terbaca kontras tinggi)
class LiquidGlassSurface extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final bool interactive;
  final bool isActive;
  final bool enableGlow;
  final bool highContrast;
  final VoidCallback? onTap;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = LandingTokens.radiusGlass,
    this.padding = const EdgeInsets.all(LandingTokens.spaceXl),
    this.interactive = false,
    this.isActive = false,
    this.enableGlow = false,
    this.highContrast = false,
    this.onTap,
  });

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final canInteract = widget.interactive || widget.onTap != null;
    final highlighted = widget.isActive || (_hovered && canInteract) || _focused;
    final liftY = (!disableAnimations && _hovered && canInteract)
        ? (_pressed ? 0.0 : -3.0)
        : 0.0;

    // Fallback ke permukaan lebih solid bila animasi/transparansi dikurangi
    final topAlpha = disableAnimations
        ? 0.96
        : (widget.highContrast ? 0.90 : (highlighted ? 0.86 : 0.78));
    final bottomAlpha = disableAnimations
        ? 0.90
        : (widget.highContrast ? 0.76 : (highlighted ? 0.66 : 0.58));

    final borderColor = highlighted
        ? LandingTokens.primary.withValues(alpha: 0.88)
        : LandingTokens.border.withValues(alpha: 0.28);

    final shadows = <BoxShadow>[
      BoxShadow(
        color: LandingTokens.text.withValues(alpha: 0.08),
        blurRadius: highlighted ? 26 : 20,
        spreadRadius: -2,
        offset: Offset(0, highlighted ? 10 : 7),
      ),
      if (widget.enableGlow || highlighted)
        BoxShadow(
          color: LandingTokens.primary.withValues(
            alpha: widget.isActive ? 0.22 : 0.14,
          ),
          blurRadius: 22,
          spreadRadius: -3,
          offset: const Offset(0, 5),
        ),
    ];

    Widget surface = AnimatedContainer(
      duration: disableAnimations
          ? Duration.zero
          : LandingTokens.motionNormal,
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(0, liftY, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        // Layer 2: Overlay & Refraction Tint (dengan warna dasar fallback solid lembut)
        color: LandingTokens.skyLightest.withValues(alpha: 0.88),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: topAlpha),
            LandingTokens.surface.withValues(alpha: bottomAlpha),
          ],
        ),
        boxShadow: shadows,
      ),
      child: CustomPaint(
        // Layer 3: Specular Rim & Inner Top Highlight
        foregroundPainter: _LiquidSpecularRimPainter(
          borderRadius: widget.borderRadius,
          rimColor: borderColor,
          focused: _focused,
          highlighted: highlighted,
        ),
        child: Padding(
          // Layer 4: Readable Foreground Content
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );

    if (widget.onTap != null) {
      surface = FocusableActionDetector(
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
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: surface,
        ),
      );
    } else if (canInteract) {
      surface = MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: surface,
      );
    }

    return surface;
  }
}

class _LiquidSpecularRimPainter extends CustomPainter {
  final double borderRadius;
  final Color rimColor;
  final bool focused;
  final bool highlighted;

  const _LiquidSpecularRimPainter({
    required this.borderRadius,
    required this.rimColor,
    required this.focused,
    required this.highlighted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final effectiveRadius = math.min(
      borderRadius,
      math.min(size.width, size.height) / 2,
    );

    // Inner top specular highlight (putih alpha 0.85 di sisi atas, memudar ke bawah)
    final innerRect = rect.deflate(1.2);
    if (innerRect.width > 0 && innerRect.height > 0) {
      final innerRRect = RRect.fromRectAndRadius(
        innerRect,
        Radius.circular(math.max(0.0, effectiveRadius - 1.2)),
      );
      final specularPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.36, 1.0],
          colors: [
            Colors.white.withValues(alpha: highlighted ? 0.95 : 0.85),
            Colors.white.withValues(alpha: 0.25),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(innerRect);
      canvas.drawRRect(innerRRect, specularPaint);
    }

    // Outer 1px refractive rim border
    final outerRect = rect.deflate(0.5);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(math.max(0.0, effectiveRadius - 0.5)),
    );
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlighted ? 1.25 : 1.0
      ..color = rimColor;
    canvas.drawRRect(outerRRect, borderPaint);

    // Focus-visible ring kontras tinggi di atas kaca (WCAG 2.2 AA)
    if (focused) {
      final focusRRect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(effectiveRadius),
      );
      final focusPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = LandingTokens.primaryStrong;
      canvas.drawRRect(focusRRect, focusPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.focused != focused ||
        oldDelegate.highlighted != highlighted;
  }
}

/// Kapsul CTA utama Liquid Glass paling terang & tajam di layar (`#0EA5E9` → `#075985`)
/// dengan inner specular shine, pendaran `#0EA5E9`, serta focus ring aksesibel.
class LiquidGlassPrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final bool expand;

  const LiquidGlassPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.padding = const EdgeInsets.symmetric(
      horizontal: LandingTokens.spaceXl,
      vertical: 14,
    ),
    this.fontSize = 15,
    this.expand = false,
  });

  @override
  State<LiquidGlassPrimaryButton> createState() =>
      _LiquidGlassPrimaryButtonState();
}

class _LiquidGlassPrimaryButtonState extends State<LiquidGlassPrimaryButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final dy = (!disableAnimations && _hovered)
        ? (_pressed ? 0.5 : -1.5)
        : 0.0;

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: Colors.white),
          const SizedBox(width: LandingTokens.spaceSm),
        ],
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: LandingTokens.style(
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: disableAnimations
                ? Duration.zero
                : LandingTokens.motionFast,
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, dy, 0),
            constraints: const BoxConstraints(minHeight: 44),
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0.0, 0.42, 1.0],
                colors: _hovered
                    ? const [
                        Color(0xFF38BDF8),
                        LandingTokens.primary,
                        LandingTokens.primaryStrong,
                      ]
                    : const [
                        LandingTokens.primary,
                        Color(0xFF0284C7),
                        LandingTokens.primaryStrong,
                      ],
              ),
              border: Border.all(
                color: _focused
                    ? LandingTokens.text
                    : Colors.white.withValues(alpha: _hovered ? 0.72 : 0.46),
                width: _focused ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: LandingTokens.primary.withValues(
                    alpha: _hovered ? 0.38 : 0.26,
                  ),
                  blurRadius: _hovered ? 22 : 16,
                  spreadRadius: -2,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: LandingTokens.text.withValues(alpha: 0.14),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: CustomPaint(
              foregroundPainter: _CapsuleTopShinePainter(hovered: _hovered),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _CapsuleTopShinePainter extends CustomPainter {
  final bool hovered;

  const _CapsuleTopShinePainter({required this.hovered});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Garis specular tipis di bagian atas kapsul
    final shineRect = Rect.fromLTWH(
      size.width * 0.08,
      0,
      size.width * 0.84,
      1.5,
    );
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: hovered ? 0.75 : 0.52),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(shineRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shineRect, const Radius.circular(2)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CapsuleTopShinePainter oldDelegate) =>
      oldDelegate.hovered != hovered;
}

/// Kapsul kontrol sekunder refraktif Liquid Glass dengan teks kontras `#082F49`.
class LiquidGlassSecondaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const LiquidGlassSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.padding = const EdgeInsets.symmetric(
      horizontal: LandingTokens.spaceXl,
      vertical: 14,
    ),
    this.fontSize = 15,
  });

  @override
  State<LiquidGlassSecondaryButton> createState() =>
      _LiquidGlassSecondaryButtonState();
}

class _LiquidGlassSecondaryButtonState
    extends State<LiquidGlassSecondaryButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final dy = (!disableAnimations && _hovered)
        ? (_pressed ? 0.5 : -1.5)
        : 0.0;

    return Semantics(
      button: true,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: disableAnimations
                ? Duration.zero
                : LandingTokens.motionFast,
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, dy, 0),
            constraints: const BoxConstraints(minHeight: 44),
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: _hovered ? 0.92 : 0.84),
                  LandingTokens.surface.withValues(
                    alpha: _hovered ? 0.78 : 0.64,
                  ),
                ],
              ),
              border: Border.all(
                color: _focused
                    ? LandingTokens.primaryStrong
                    : (_hovered
                        ? LandingTokens.primary
                        : LandingTokens.border.withValues(alpha: 0.34)),
                width: _focused ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: LandingTokens.text.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
                if (_hovered)
                  BoxShadow(
                    color: LandingTokens.primary.withValues(alpha: 0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: 18,
                    color: LandingTokens.primaryStrong,
                  ),
                  const SizedBox(width: LandingTokens.spaceSm),
                ],
                Text(
                  widget.label,
                  style: LandingTokens.style(
                    fontSize: widget.fontSize,
                    fontWeight: FontWeight.w700,
                    color: LandingTokens.text,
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
