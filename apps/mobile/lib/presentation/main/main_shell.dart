import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/auth/role_guard.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/auth_provider.dart';
import '../../services/class_provider.dart';
import '../ai/ai_tutor_screen.dart';
import '../common/app_logo.dart';
import '../common/hutao_avatar.dart';
import '../discussion/discussion_list_screen.dart';
import '../meeting/meeting_list_screen.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/responsive_container.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  static String? activeClassId;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late PageController _pageController;
  bool _isProgrammaticJump = false;
  int _currentIndex = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _pages = [
      const DashboardScreen(),
      const MeetingListScreen(),
      const AiTutorScreen(),
      const DiscussionListScreen(),
      const ProfileScreen(),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isInsideGoRouter(context)) {
      final targetIndex = _calculateSelectedIndex(context);
      _currentIndex = targetIndex;
      _pages[targetIndex] = widget.child;
      if (!_pageController.hasClients && _pageController.initialPage != targetIndex) {
        _pageController = PageController(initialPage: targetIndex);
      }
    }
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInsideGoRouter(context)) return;

    final targetIndex = _calculateSelectedIndex(context);
    _pages[targetIndex] = widget.child;

    if (_pageController.hasClients &&
        _pageController.page?.round() != targetIndex &&
        !_isProgrammaticJump) {
      _currentIndex = targetIndex;
      final currentPos = _pageController.page?.round() ?? 0;
      final diff = (currentPos - targetIndex).abs();
      if (diff > 1) {
        _pageController.jumpToPage(targetIndex);
      } else {
        _pageController.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool _isInsideGoRouter(BuildContext context) {
    try {
      GoRouterState.of(context);
      return true;
    } catch (_) {
      return false;
    }
  }

  int _calculateSelectedIndex(BuildContext context) {
    String location = '';
    String? queryClassId;
    try {
      final uri = GoRouterState.of(context).uri;
      location = uri.path;
      queryClassId = uri.queryParameters['classId'];
    } catch (_) {}

    if (queryClassId != null && queryClassId.trim().isNotEmpty && queryClassId.trim() != 'default_class') {
      MainShell.activeClassId = queryClassId.trim();
    }
    if (location.startsWith(AppConstants.dashboardRoute)) return 0;
    if (location.startsWith(AppConstants.materiRoute)) return 1;
    if (location.startsWith(AppConstants.aiRoute)) return 2;
    if (location.startsWith(AppConstants.diskusiRoute)) return 3;
    if (location.startsWith(AppConstants.profileRoute)) return 4;
    return 0;
  }

  void _onPageChanged(int index) {
    if (_isProgrammaticJump) {
      if (index == _currentIndex) {
        _isProgrammaticJump = false;
      }
      return;
    }

    _currentIndex = index;
    _syncRouteFromSwipe(index);
  }

  void _syncRouteFromSwipe(int index) {
    switch (index) {
      case 0:
        context.go(AppConstants.dashboardRoute);
        break;
      case 1:
        final classProvider = context.read<ClassProvider>();
        final targetClassId = classProvider.selectedClassId ??
            (classProvider.hasSingleClass ? classProvider.singleClassId : null) ??
            MainShell.activeClassId;

        if (targetClassId != null && targetClassId.isNotEmpty && targetClassId != 'default_class') {
          context.go('${AppConstants.materiRoute}?classId=$targetClassId');
        } else {
          final l10n = AppLocalizations.of(context);
          _isProgrammaticJump = true;
          _currentIndex = 0;
          if (_pageController.hasClients) {
            _pageController.animateToPage(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
          context.go(AppConstants.dashboardRoute);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.navSelectClassFirst),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        break;
      case 2:
        context.go(AppConstants.aiRoute);
        break;
      case 3:
        final classProvider = context.read<ClassProvider>();
        final targetClassId = classProvider.selectedClassId ??
            (classProvider.hasSingleClass ? classProvider.singleClassId : null) ??
            MainShell.activeClassId;

        if (targetClassId != null && targetClassId.isNotEmpty && targetClassId != 'default_class') {
          context.go('${AppConstants.diskusiRoute}?classId=$targetClassId');
        } else {
          context.go(AppConstants.diskusiRoute);
        }
        break;
      case 4:
        context.go(AppConstants.profileRoute);
        break;
    }
  }

  void _onItemTapped(int index, BuildContext context) {
    if (!_isInsideGoRouter(context)) return;
    if (index == _currentIndex) return;

    final diff = (index - _currentIndex).abs();
    _isProgrammaticJump = true;
    _currentIndex = index;

    if (_pageController.hasClients) {
      if (diff > 1) {
        _pageController.jumpToPage(index);
      } else {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }

    _syncRouteFromSwipe(index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isRouter = _isInsideGoRouter(context);

    AuthProvider? authProvider;
    try {
      authProvider = context.watch<AuthProvider>();
    } catch (_) {
      authProvider = null;
    }

    // Saat proses logout atau sesi tidak lagi terautentikasi, segera lepaskan 5 tab
    // agar ProfileScreen tidak merender fallback "Pengguna Farlean" dan tab lain
    // tidak memicu query Firestore tanpa autentikasi sementara GoRouter mengarahkan ke /login.
    if (isRouter &&
        authProvider != null &&
        (!authProvider.isAuthenticated || authProvider.isSigningOut)) {
      return Scaffold(
        backgroundColor: context.backgroundColor,
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final selectedIndex = isRouter ? _calculateSelectedIndex(context) : 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop =
            constraints.maxWidth >= ResponsiveContainer.desktopBreakpoint;

        Widget bodyWidget;
        if (!isRouter) {
          bodyWidget = widget.child;
        } else {
          final uid = authProvider?.firebaseUser?.uid ?? 'guest';
          bodyWidget = PageView(
            key: ValueKey(uid),
            controller: _pageController,
            onPageChanged: _onPageChanged,
            physics: isDesktop
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            children: _pages,
          );
        }

        if (isDesktop) {
          final disableAnimations = MediaQuery.of(context).disableAnimations;
          final isStaff = RoleGuard.isStaff(authProvider?.appUser);
          final workspaceLabel = isStaff
              ? l10n.dashboardTeacherRoleBadge
              : l10n.activeClassRoleStudent;

          return Scaffold(
            backgroundColor: context.backgroundColor,
            body: AppAtmosphericSkyBackdrop(
              child: Row(
                children: [
                  _DesktopSidebar(
                    selectedIndex: selectedIndex,
                    disableAnimations: disableAnimations,
                    workspaceLabel: workspaceLabel,
                    onDestinationSelected: (index) =>
                        _onItemTapped(index, context),
                    destinations: [
                      _SidebarDestination(
                        icon: Icons.grid_view_rounded,
                        label: l10n.navHome,
                      ),
                      _SidebarDestination(
                        icon: Icons.menu_book_rounded,
                        label: l10n.navMaterials,
                      ),
                      _SidebarDestination(
                        label: l10n.navAiTutor,
                        isHighlight: true,
                        customIcon: selectedIndex == 2
                            ? Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                padding: const EdgeInsets.all(1.0),
                                child: const HutaoAvatar(size: 18),
                              )
                            : const Opacity(
                                opacity: 0.85,
                                child: HutaoAvatar(size: 20),
                              ),
                      ),
                      _SidebarDestination(
                        icon: Icons.forum_rounded,
                        label: l10n.navDiscussion,
                      ),
                      _SidebarDestination(
                        icon: Icons.person_rounded,
                        label: l10n.navProfile,
                      ),
                    ],
                  ),
                  Expanded(
                    child: ResponsiveContainer.content(
                      child: bodyWidget,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: bodyWidget,
          bottomNavigationBar: SafeArea(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: context.borderColor),
                boxShadow: [
                  BoxShadow(
                    color: context.isDarkMode ? Colors.black45 : const Color(0x0F000000),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    context,
                    index: 0,
                    selectedIndex: selectedIndex,
                    icon: Icons.grid_view_rounded,
                    label: l10n.navHome,
                  ),
                  _buildNavItem(
                    context,
                    index: 1,
                    selectedIndex: selectedIndex,
                    icon: Icons.menu_book_rounded,
                    label: l10n.navMaterials,
                  ),
                  _buildNavItem(
                    context,
                    index: 2,
                    selectedIndex: selectedIndex,
                    customIcon: selectedIndex == 2
                        ? Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.secondaryColor,
                                width: 1.5,
                              ),
                            ),
                            padding: const EdgeInsets.all(1.0),
                            child: const HutaoAvatar(size: 20),
                          )
                        : const Opacity(
                            opacity: 0.65,
                            child: HutaoAvatar(size: 22),
                          ),
                    label: l10n.navAiTutor,
                    isHighlight: true,
                  ),
                  _buildNavItem(
                    context,
                    index: 3,
                    selectedIndex: selectedIndex,
                    icon: Icons.forum_rounded,
                    label: l10n.navDiscussion,
                  ),
                  _buildNavItem(
                    context,
                    index: 4,
                    selectedIndex: selectedIndex,
                    icon: Icons.person_rounded,
                    label: l10n.navProfile,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required int index,
    required int selectedIndex,
    IconData? icon,
    Widget? customIcon,
    required String label,
    bool isHighlight = false,
  }) {
    final isSelected = index == selectedIndex;
    final primaryColor = isHighlight ? context.secondaryColor : context.primaryColor;

    Widget iconWidget;
    if (customIcon != null) {
      iconWidget = customIcon;
    } else {
      iconWidget = Icon(
        icon,
        size: 22,
        color: isSelected ? primaryColor : context.textSecondaryColor,
      );
    }

    return Expanded(
      child: InkWell(
        onTap: () => _onItemTapped(index, context),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 24,
                width: 24,
                child: Center(child: iconWidget),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? primaryColor : context.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarDestination {
  final IconData? icon;
  final Widget? customIcon;
  final String label;
  final bool isHighlight;

  const _SidebarDestination({
    this.icon,
    this.customIcon,
    required this.label,
    this.isHighlight = false,
  });
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final bool disableAnimations;
  final String workspaceLabel;
  final ValueChanged<int> onDestinationSelected;
  final List<_SidebarDestination> destinations;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.disableAnimations,
    required this.workspaceLabel,
    required this.onDestinationSelected,
    required this.destinations,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return SafeArea(
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceMd,
          AppTheme.spaceMd,
          0,
          AppTheme.spaceMd,
        ),
        child: SizedBox(
          width: 236,
          child: AppLiquidGlassPanel(
            borderRadius: AppTheme.radiusGlass,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppTheme.surfaceVariantDark.withValues(alpha: 0.65)
                              : AppTheme.primarySoft.withValues(alpha: 0.65),
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusMd),
                          border: Border.all(
                            color: context.strongBorderColor.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: const AppLogo(size: 26, isCompact: true),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.appName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              workspaceLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: context.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: context.borderColor.withValues(alpha: 0.55),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Text(
                    'WORKSPACE',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                    itemCount: destinations.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppTheme.spaceXs),
                    itemBuilder: (context, index) {
                      return _DesktopSidebarItem(
                        destination: destinations[index],
                        isSelected: index == selectedIndex,
                        disableAnimations: disableAnimations,
                        onTap: () => onDestinationSelected(index),
                      );
                    },
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: context.borderColor.withValues(alpha: 0.55),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppTheme.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'v${AppConstants.appVersion}',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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

class _DesktopSidebarItem extends StatefulWidget {
  final _SidebarDestination destination;
  final bool isSelected;
  final bool disableAnimations;
  final VoidCallback onTap;

  const _DesktopSidebarItem({
    required this.destination,
    required this.isSelected,
    required this.disableAnimations,
    required this.onTap,
  });

  @override
  State<_DesktopSidebarItem> createState() => _DesktopSidebarItemState();
}

class _DesktopSidebarItemState extends State<_DesktopSidebarItem> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final highlighted = _isHovered || _isFocused;

    final BoxDecoration decoration;
    if (widget.isSelected) {
      decoration = BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.primary,
            AppTheme.primaryStrong,
          ],
        ),
        border: Border.all(
          color: _isFocused
              ? (isDark ? Colors.white : AppTheme.textPrimary)
              : Colors.white.withValues(alpha: 0.52),
          width: _isFocused ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: isDark ? 0.30 : 0.22),
            blurRadius: 14,
            spreadRadius: -2,
            offset: const Offset(0, 4),
          ),
        ],
      );
    } else {
      decoration = BoxDecoration(
        color: highlighted
            ? (isDark
                ? AppTheme.surfaceVariantDark.withValues(alpha: 0.45)
                : AppTheme.primarySoft.withValues(alpha: 0.55))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(
          color: _isFocused
              ? context.strongBorderColor
              : (highlighted
                  ? AppTheme.primary.withValues(alpha: 0.42)
                  : Colors.transparent),
          width: _isFocused ? 2.0 : 1.0,
        ),
      );
    }

    final Color fgColor = widget.isSelected
        ? Colors.white
        : (highlighted
            ? context.textPrimaryColor
            : context.textSecondaryColor);

    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _isFocused = v),
      onShowHoverHighlight: (v) => setState(() => _isHovered = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: widget.disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: decoration,
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Center(
                  child: widget.destination.customIcon ??
                      Icon(
                        widget.destination.icon,
                        size: 18,
                        color: widget.isSelected
                            ? Colors.white
                            : (highlighted
                                ? context.primaryAccent
                                : context.textSecondaryColor),
                      ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: widget.isSelected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    letterSpacing: 0,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
