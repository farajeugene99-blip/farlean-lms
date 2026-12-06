import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'app_liquid_glass.dart';

/// Floating toolbar chrome **Liquid Glass** untuk halaman turunan pada viewport
/// desktop (`>= 1024px`), menggantikan AppBar mobile penuh dan FAB melayang.
class DesktopSubpageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? badgeLabel;
  final Color? badgeColor;
  final VoidCallback? onBack;
  final String backLabel;
  final List<Widget>? actions;
  final EdgeInsetsGeometry padding;

  const DesktopSubpageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.badgeLabel,
    this.badgeColor,
    this.onBack,
    this.backLabel = 'Kembali',
    this.actions,
    this.padding = const EdgeInsets.fromLTRB(28, 20, 28, 8),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final resolvedBadgeColor = badgeColor ?? context.primaryAccent;

    return Padding(
      padding: padding,
      child: AppLiquidGlassPanel(
        borderRadius: AppTheme.radiusGlass,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxActionsWidth =
                (constraints.maxWidth * 0.60).clamp(200.0, constraints.maxWidth);

            return Row(
              children: [
                AppLiquidGlassButton(
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  icon: Icons.arrow_back_rounded,
                  label: backLabel,
                  isPrimary: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  fontSize: 13,
                ),
                const SizedBox(width: AppTheme.spaceLg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0,
                                color: context.textPrimaryColor,
                              ),
                            ),
                          ),
                          if (badgeLabel != null && badgeLabel!.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: resolvedBadgeColor.withAlpha(
                                  isDark ? 42 : 24,
                                ),
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusPill),
                                border: Border.all(
                                  color: resolvedBadgeColor.withAlpha(
                                    isDark ? 110 : 75,
                                  ),
                                ),
                              ),
                              child: Text(
                                badgeLabel!,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: resolvedBadgeColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (actions != null && actions!.isNotEmpty) ...[
                  const SizedBox(width: AppTheme.spaceLg),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxActionsWidth),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppTheme.spaceSm,
                      runSpacing: AppTheme.spaceSm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions!,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Kartu konten solid interaktif desktop dengan border tegas `1px`, radius `12px`,
/// dan hover lift `-2px` yang menghormati [MediaQuery.disableAnimations].
class DesktopHoverSurface extends StatefulWidget {
  final Widget child;
  final Color? accentColor;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  const DesktopHoverSurface({
    super.key,
    required this.child,
    this.accentColor,
    this.borderRadius = AppTheme.radiusLg,
    this.padding,
    this.margin,
    this.onTap,
  });

  @override
  State<DesktopHoverSurface> createState() => _DesktopHoverSurfaceState();
}

class _DesktopHoverSurfaceState extends State<DesktopHoverSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final activeHover = _hovered && !disableAnimations;
    final isDark = context.isDarkMode;
    final resolvedAccent = widget.accentColor ?? AppTheme.primary;

    final content = AnimatedContainer(
      margin: widget.margin,
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(0, activeHover ? -2 : 0, 0),
      decoration: BoxDecoration(
        color: context.solidContentColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: _hovered ? resolvedAccent : context.borderColor,
          width: _hovered ? 1.25 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: _hovered ? 0.34 : 0.20)
                : AppTheme.textPrimary.withValues(
                    alpha: _hovered ? 0.10 : 0.05,
                  ),
            blurRadius: _hovered ? 18 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: widget.onTap != null
            ? InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                child: widget.padding != null
                    ? Padding(padding: widget.padding!, child: widget.child)
                    : widget.child,
              )
            : (widget.padding != null
                ? Padding(padding: widget.padding!, child: widget.child)
                : widget.child),
      ),
    );

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: content,
    );
  }
}
