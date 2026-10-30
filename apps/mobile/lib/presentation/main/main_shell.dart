import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/class_provider.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/auth_provider.dart';
import '../../services/class_provider.dart';
import '../ai/ai_tutor_screen.dart';
import '../common/hutao_avatar.dart';
import '../discussion/discussion_list_screen.dart';
import '../meeting/meeting_list_screen.dart';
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
    final selectedIndex = isRouter ? _calculateSelectedIndex(context) : 0;

    Widget bodyWidget;
    if (!isRouter) {
      bodyWidget = widget.child;
    } else {
      final authProvider = context.watch<AuthProvider>();
      final uid = authProvider.firebaseUser?.uid ?? 'guest';
      bodyWidget = PageView(
        key: ValueKey(uid),
        controller: _pageController,
        onPageChanged: _onPageChanged,
        physics: const PageScrollPhysics(),
        children: _pages,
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
