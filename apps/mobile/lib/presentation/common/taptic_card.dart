import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TapticCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final Color? glowColor;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;

  const TapticCard({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.96, // Mengecil 4% saat ditekan
    this.glowColor,
    this.borderRadius,
    this.backgroundColor,
    this.border,
    this.padding,
  });

  @override
  State<TapticCard> createState() => _TapticCardState();
}

class _TapticCardState extends State<TapticCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 140),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: widget.scaleDown).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap == null) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    setState(() => _isPressed = true);
    _controller.forward();
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap == null) return;
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  void _onTapCancel() {
    if (widget.onTap == null) return;
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(16);
    final theme = Theme.of(context);
    final defaultGlow = widget.glowColor ?? theme.primaryColor.withAlpha(36);

    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      child: Listener(
        onPointerDown: (event) {
          if (widget.onTap == null) return;
          try {
            HapticFeedback.lightImpact();
          } catch (_) {}
          setState(() => _isPressed = true);
          _controller.forward();
        },
        onPointerUp: (event) {
          if (widget.onTap == null) return;
          setState(() => _isPressed = false);
          _controller.reverse();
        },
        onPointerCancel: (event) {
          if (widget.onTap == null) return;
          setState(() => _isPressed = false);
          _controller.reverse();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Transform.scale(
                key: const Key('taptic_card_transform'),
                scale: _scaleAnimation.value,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeOutCubic,
                  padding: widget.padding,
                  decoration: BoxDecoration(
                    color: widget.backgroundColor ?? theme.cardColor,
                    borderRadius: radius,
                    border: widget.border,
                    boxShadow: _isPressed
                        ? [
                            BoxShadow(
                              color: defaultGlow,
                              blurRadius: 18,
                              spreadRadius: 2,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : [
                            BoxShadow(
                              color: Colors.black.withAlpha(10),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: widget.child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
