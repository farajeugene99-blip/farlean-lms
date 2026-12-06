import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_provider.dart';
import '../common/app_logo.dart';
import '../widgets/web_smooth_scroll.dart';
import 'widgets/landing_bento_features.dart';
import 'widgets/landing_hero_section.dart';
import 'widgets/landing_role_switcher.dart';
import 'widgets/landing_tokens.dart';
import 'widgets/landing_workflow_and_footer.dart';

/// Web Landing Page Farlean LMS dengan spesifikasi **farlean-lms Design System**:
/// Sky Palette, Condensed UI (`Roboto Condensed`), material **Liquid Glass**,
/// serta **Antigravity Inertial Scroll & Spatial Float**.
///
/// Hanya ditampilkan sebagai halaman awal pada target Flutter Web (`kIsWeb`).
class WebLandingScreen extends StatefulWidget {
  const WebLandingScreen({super.key});

  @override
  State<WebLandingScreen> createState() => _WebLandingScreenState();
}

class _WebLandingScreenState extends State<WebLandingScreen> {
  final WebSmoothScrollController _scrollController =
      WebSmoothScrollController();
  final GlobalKey _rolesKey = GlobalKey();
  final GlobalKey _featuresKey = GlobalKey();
  final GlobalKey _workflowKey = GlobalKey();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    final isScrolled =
        _scrollController.hasClients && _scrollController.offset > 8;
    if (isScrolled != _isScrolled && mounted) {
      setState(() => _isScrolled = isScrolled);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return;
    _scrollController.syncToCurrentOffset();
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    Scrollable.ensureVisible(
      targetContext,
      duration: disableAnimations
          ? Duration.zero
          : LandingTokens.motionSlow,
      curve: Curves.easeOutCubic,
    );
  }

  void _goToLogin() => context.go(AppConstants.loginRoute);

  void _goToRegister() => context.go(AppConstants.registerRoute);

  void _goToDashboard() => context.go(AppConstants.dashboardRoute);

  @override
  Widget build(BuildContext context) {
    AuthProvider? authProvider;
    try {
      authProvider = context.watch<AuthProvider>();
    } catch (_) {
      authProvider = null;
    }
    final isAuthenticated = authProvider?.isAuthenticated ?? false;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return Theme(
      data: LandingTokens.buildTheme(AppTheme.lightTheme),
      child: Scaffold(
        backgroundColor: LandingTokens.surface,
        body: Stack(
          children: [
            // Lapisan 1: Atmospheric Sky Depth Field & cahaya latar (scrollOffset * 0.08, maks ±14px)
            Positioned.fill(
              child: RepaintBoundary(
                child: ValueListenableBuilder<double>(
                  valueListenable: _scrollController.offsetListenable,
                  builder: (context, scrollOffset, _) {
                    final parallaxY = disableAnimations
                        ? 0.0
                        : (-scrollOffset * 0.08).clamp(-14.0, 14.0);
                    return AtmosphericSkyDepthField(
                      parallaxOffsetY: parallaxY,
                    );
                  },
                ),
              ),
            ),

            // Konten utama dengan Inertial Smooth Scroll
            Positioned.fill(
              child: WebSmoothScroll(
                controller: _scrollController,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 84)),
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: LandingHeroSection(
                          isAuthenticated: isAuthenticated,
                          scrollOffsetListenable:
                              _scrollController.offsetListenable,
                          onPrimaryTap: isAuthenticated
                              ? _goToDashboard
                              : _goToRegister,
                          onSecondaryTap: () => _scrollToSection(_workflowKey),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: LandingRoleSwitcherSection(
                          key: _rolesKey,
                          onPrimaryTap: isAuthenticated
                              ? _goToDashboard
                              : _goToRegister,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: LandingBentoFeaturesSection(key: _featuresKey),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: LandingWorkflowSection(key: _workflowKey),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: LandingBottomCtaAndFooter(
                          isAuthenticated: isAuthenticated,
                          onRegisterTap: _goToRegister,
                          onLoginTap: _goToLogin,
                          onDashboardTap: _goToDashboard,
                          onFeaturesTap: () => _scrollToSection(_featuresKey),
                          onRolesTap: () => _scrollToSection(_rolesKey),
                          onWorkflowTap: () => _scrollToSection(_workflowKey),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Floating Liquid Glass Navbar (margin-top: 12px, terpusat)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _FloatingGlassNavBar(
                isAuthenticated: isAuthenticated,
                onFeaturesTap: () => _scrollToSection(_featuresKey),
                onRolesTap: () => _scrollToSection(_rolesKey),
                onWorkflowTap: () => _scrollToSection(_workflowKey),
                onLoginTap: _goToLogin,
                onRegisterTap: _goToRegister,
                onDashboardTap: _goToDashboard,
                isScrolled: _isScrolled,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingGlassNavBar extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onFeaturesTap;
  final VoidCallback onRolesTap;
  final VoidCallback onWorkflowTap;
  final VoidCallback onLoginTap;
  final VoidCallback onRegisterTap;
  final VoidCallback onDashboardTap;
  final bool isScrolled;

  const _FloatingGlassNavBar({
    required this.isAuthenticated,
    required this.onFeaturesTap,
    required this.onRolesTap,
    required this.onWorkflowTap,
    required this.onLoginTap,
    required this.onRegisterTap,
    required this.onDashboardTap,
    required this.isScrolled,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isCompactMobile = width < 480;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: LandingTokens.spaceMd),
        child: LandingContainer(
          child: LiquidGlassSurface(
            borderRadius: LandingTokens.radiusPill,
            highContrast: true,
            isActive: isScrolled,
            enableGlow: isScrolled,
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop
                  ? LandingTokens.spaceXl
                  : (isCompactMobile
                      ? LandingTokens.spaceMd
                      : LandingTokens.spaceLg),
              vertical: LandingTokens.spaceSm,
            ),
            child: Row(
              children: [
                // Kiri: Logo & nama brand
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppLogo(size: isCompactMobile ? 28 : 34, isCompact: true),
                      SizedBox(
                        width: isCompactMobile
                            ? LandingTokens.spaceSm
                            : LandingTokens.spaceMd,
                      ),
                      Flexible(
                        child: Text(
                          AppConstants.appName,
                          overflow: TextOverflow.ellipsis,
                          style: LandingTokens.style(
                            fontSize: isCompactMobile ? 15.5 : 18.5,
                            fontWeight: FontWeight.w700,
                            color: LandingTokens.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Tengah: Pill link navigasi ke section (desktop >= 1024px)
                if (isDesktop) ...[
                  const Spacer(),
                  _NavPillLink(label: 'Fitur', onTap: onFeaturesTap),
                  const SizedBox(width: LandingTokens.spaceXs),
                  _NavPillLink(
                    label: 'Pengajar & Mahasiswa',
                    onTap: onRolesTap,
                  ),
                  const SizedBox(width: LandingTokens.spaceXs),
                  _NavPillLink(label: 'Alur Kerja', onTap: onWorkflowTap),
                  const Spacer(),
                ] else
                  const Spacer(),

                // Kanan: Tombol auth-aware kapsul berkilau + menu ringkas di layar < 1024px
                if (isAuthenticated)
                  LiquidGlassPrimaryButton(
                    onPressed: onDashboardTap,
                    icon: Icons.dashboard_rounded,
                    label: isCompactMobile ? 'Dashboard' : 'Buka Dashboard',
                    fontSize: isCompactMobile ? 13 : 14,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompactMobile
                          ? LandingTokens.spaceMd
                          : LandingTokens.spaceLg,
                      vertical: 10,
                    ),
                  )
                else ...[
                  _NavPillLink(
                    label: 'Masuk',
                    onTap: onLoginTap,
                    strongText: true,
                    compact: isCompactMobile,
                  ),
                  SizedBox(
                    width: isCompactMobile
                        ? LandingTokens.spaceXs
                        : LandingTokens.spaceSm,
                  ),
                  LiquidGlassPrimaryButton(
                    onPressed: onRegisterTap,
                    label: 'Mulai Gratis',
                    fontSize: isCompactMobile ? 13 : 14,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompactMobile
                          ? LandingTokens.spaceMd
                          : LandingTokens.spaceLg,
                      vertical: 10,
                    ),
                  ),
                ],

                if (!isDesktop) ...[
                  const SizedBox(width: LandingTokens.spaceXs),
                  PopupMenuButton<String>(
                    tooltip: 'Menu Navigasi',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    color: LandingTokens.solidTint,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(LandingTokens.radiusLg),
                      side: BorderSide(
                        color: LandingTokens.border.withValues(alpha: 0.35),
                      ),
                    ),
                    icon: const Icon(
                      Icons.menu_rounded,
                      size: 22,
                      color: LandingTokens.text,
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'features':
                          onFeaturesTap();
                        case 'roles':
                          onRolesTap();
                        case 'workflow':
                          onWorkflowTap();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'features',
                        child: Text(
                          'Fitur',
                          style: LandingTokens.style(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: LandingTokens.text,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'roles',
                        child: Text(
                          'Pengajar & Mahasiswa',
                          style: LandingTokens.style(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: LandingTokens.text,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'workflow',
                        child: Text(
                          'Alur Kerja',
                          style: LandingTokens.style(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: LandingTokens.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavPillLink extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool strongText;
  final bool compact;

  const _NavPillLink({
    required this.label,
    required this.onTap,
    this.strongText = false,
    this.compact = false,
  });

  @override
  State<_NavPillLink> createState() => _NavPillLinkState();
}

class _NavPillLinkState extends State<_NavPillLink> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final highlighted = _hovered || _focused;

    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : LandingTokens.motionFast,
          constraints: const BoxConstraints(minHeight: 40),
          padding: EdgeInsets.symmetric(
            horizontal:
                widget.compact ? LandingTokens.spaceSm : LandingTokens.spaceMd,
            vertical: LandingTokens.spaceSm,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: highlighted
                ? LandingTokens.primarySoft.withValues(alpha: 0.72)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            border: Border.all(
              color: _focused
                  ? LandingTokens.primaryStrong
                  : (highlighted
                      ? LandingTokens.primary.withValues(alpha: 0.45)
                      : Colors.transparent),
              width: _focused ? 2.0 : 1.0,
            ),
          ),
          child: Text(
            widget.label,
            style: LandingTokens.style(
              fontSize: widget.compact ? 13.5 : 14.5,
              fontWeight:
                  widget.strongText || highlighted ? FontWeight.w700 : FontWeight.w500,
              color: highlighted
                  ? LandingTokens.text
                  : (widget.strongText
                      ? LandingTokens.text
                      : LandingTokens.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
