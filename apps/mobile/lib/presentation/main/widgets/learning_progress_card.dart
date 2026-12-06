import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/auth/role_guard.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../services/auth_provider.dart';
import '../../../services/class_provider.dart';
import '../../../services/dashboard_stats_service.dart';
import '../../widgets/responsive_container.dart';

class LearningProgressCard extends StatefulWidget {
  final DashboardStatsService? statsService;
  final EdgeInsetsGeometry? margin;

  const LearningProgressCard({
    super.key,
    this.statsService,
    this.margin,
  });

  @override
  State<LearningProgressCard> createState() => _LearningProgressCardState();
}

class _LearningProgressCardState extends State<LearningProgressCard> {
  late final DashboardStatsService _statsService;
  StudentDashboardStats? _studentStats;
  TeacherDashboardStats? _teacherStats;
  bool _isLoading = false;
  String? _loadedClassId;
  int _requestSeed = 0;

  @override
  void initState() {
    super.initState();
    _statsService = widget.statsService ?? DashboardStatsService();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkAndLoadStats();
  }

  void _checkAndLoadStats() {
    final classProvider = context.read<ClassProvider>();
    final activeClassId = classProvider.selectedClassId ??
        (classProvider.availableActiveClasses.length == 1
            ? classProvider.availableActiveClasses.first.id
            : null);

    if (activeClassId != _loadedClassId) {
      _loadStats(activeClassId);
    }
  }

  Future<void> _loadStats(String? classId) async {
    final reqId = ++_requestSeed;

    if (classId == null || classId.isEmpty || classId == 'default_class') {
      if (mounted && reqId == _requestSeed) {
        setState(() {
          _studentStats = null;
          _teacherStats = null;
          _isLoading = false;
          _loadedClassId = null;
        });
      }
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final uid = authProvider.firebaseUser?.uid ?? '';

    setState(() {
      _isLoading = true;
      _loadedClassId = classId;
    });

    try {
      if (isStaff) {
        final stats = await _statsService.getTeacherStats(classId: classId);
        if (!mounted || reqId != _requestSeed) return;
        setState(() {
          _teacherStats = stats;
          _isLoading = false;
        });
      } else {
        final stats = await _statsService.getStudentStats(classId: classId, uid: uid);
        if (!mounted || reqId != _requestSeed) return;
        setState(() {
          _studentStats = stats;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted || reqId != _requestSeed) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final classProvider = context.watch<ClassProvider>();
    final authProvider = context.watch<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);

    final activeClassId = classProvider.selectedClassId ??
        (classProvider.availableActiveClasses.length == 1
            ? classProvider.availableActiveClasses.first.id
            : null);

    // Jika belum ada kelas aktif dipilih, jangan tampilkan kartu progres
    if (activeClassId == null) {
      return const SizedBox.shrink();
    }

    // Refresh jika classId berubah dari luar (walaupun request sebelumnya masih berjalan)
    if (activeClassId != _loadedClassId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && activeClassId != _loadedClassId) {
          _loadStats(activeClassId);
        }
      });
    }

    if (_isLoading) {
      return Card(
        margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }

    final isDesktop = ResponsiveContainer.isDesktop(context);
    if (isStaff) {
      return _buildTeacherCard(
        context,
        l10n,
        _teacherStats ?? TeacherDashboardStats.empty(),
        isDesktop: isDesktop,
      );
    } else {
      return _buildStudentCard(
        context,
        l10n,
        _studentStats ?? StudentDashboardStats.empty(),
        isDesktop: isDesktop,
      );
    }
  }

  Widget _buildStudentCard(
    BuildContext context,
    AppLocalizations l10n,
    StudentDashboardStats stats, {
    required bool isDesktop,
  }) {
    final percent = (stats.progress * 100).toInt();

    if (isDesktop) {
      final isDark = context.isDarkMode;
      return Container(
        margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(isDark ? 45 : 10),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.primaryColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.insights_rounded, color: context.primaryColor, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.dashboardStudentProgressTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.primaryColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$percent%',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: context.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: stats.progress,
                minHeight: 8,
                backgroundColor: context.borderColor.withAlpha(80),
                color: context.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatMaterials,
                    value: '${stats.completedMaterials}/${stats.totalMaterials}',
                    icon: Icons.menu_book_rounded,
                    accentColor: context.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatQuizzes,
                    value: '${stats.completedQuizzes}/${stats.totalQuizzes}',
                    icon: Icons.quiz_rounded,
                    accentColor: context.secondaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatAssignments,
                    value: '${stats.completedAssignments}/${stats.totalAssignments}',
                    icon: Icons.task_alt_rounded,
                    accentColor: const Color(0xFF0284C7),
                  ),
                ),
                if (stats.averageScore != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DesktopKpiTile(
                      label: l10n.dashboardStatAverage,
                      value: stats.averageScore!.toStringAsFixed(1),
                      icon: Icons.star_rounded,
                      accentColor: AppTheme.success,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return Card(
      margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insights_rounded, color: AppTheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  l10n.dashboardStudentProgressTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$percent%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: stats.progress,
                minHeight: 8,
                backgroundColor: context.borderColor.withAlpha(80),
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatMaterials,
                    value: '${stats.completedMaterials}/${stats.totalMaterials}',
                    icon: Icons.menu_book_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatQuizzes,
                    value: '${stats.completedQuizzes}/${stats.totalQuizzes}',
                    icon: Icons.quiz_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatAssignments,
                    value: '${stats.completedAssignments}/${stats.totalAssignments}',
                    icon: Icons.task_alt_rounded,
                  ),
                ),
                if (stats.averageScore != null) ...[
                  Container(height: 28, width: 1, color: context.borderColor),
                  Expanded(
                    child: _buildMiniStatItem(
                      context,
                      label: l10n.dashboardStatAverage,
                      value: stats.averageScore!.toStringAsFixed(1),
                      icon: Icons.star_rounded,
                      valueColor: AppTheme.success,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeacherCard(
    BuildContext context,
    AppLocalizations l10n,
    TeacherDashboardStats stats, {
    required bool isDesktop,
  }) {
    if (isDesktop) {
      final isDark = context.isDarkMode;
      return Container(
        margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(isDark ? 45 : 10),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.primaryColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.analytics_rounded, color: context.primaryColor, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.dashboardTeacherOverviewTitle,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.secondaryColor.withAlpha(22),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.secondaryColor.withAlpha(55)),
                  ),
                  child: Text(
                    l10n.dashboardTeacherRoleBadge,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: context.secondaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatMeetings,
                    value: '${stats.activeMeetingsCount}',
                    icon: Icons.event_note_rounded,
                    accentColor: context.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatStudents,
                    value: '${stats.activeStudentsCount}',
                    icon: Icons.people_alt_rounded,
                    accentColor: const Color(0xFF0D9488),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatEvaluations,
                    value: '${stats.totalEvaluationsCount}',
                    icon: Icons.quiz_rounded,
                    accentColor: context.secondaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DesktopKpiTile(
                    label: l10n.dashboardStatAssignments,
                    value: '${stats.totalAssignmentsCount}',
                    icon: Icons.task_alt_rounded,
                    accentColor: const Color(0xFF0284C7),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Card(
      margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.analytics_rounded, color: AppTheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.dashboardTeacherOverviewTitle,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.dashboardTeacherRoleBadge,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.secondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatMeetings,
                    value: '${stats.activeMeetingsCount}',
                    icon: Icons.event_note_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatStudents,
                    value: '${stats.activeStudentsCount}',
                    icon: Icons.people_alt_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatEvaluations,
                    value: '${stats.totalEvaluationsCount}',
                    icon: Icons.quiz_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: l10n.dashboardStatAssignments,
                    value: '${stats.totalAssignmentsCount}',
                    icon: Icons.task_alt_rounded,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStatItem(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    Color? valueColor,
  }) {
    return Column(
      children: [
        Icon(icon, size: 16, color: context.textSecondaryColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: valueColor ?? context.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: context.textSecondaryColor,
          ),
        ),
      ],
    );
  }
}

class _DesktopKpiTile extends StatefulWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const _DesktopKpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  State<_DesktopKpiTile> createState() => _DesktopKpiTileState();
}

class _DesktopKpiTileState extends State<_DesktopKpiTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final activeHover = _hovered && !disableAnimations;
    final isDark = context.isDarkMode;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, activeHover ? -3 : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: context.backgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered
                ? widget.accentColor.withAlpha(120)
                : context.borderColor,
            width: 1,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withAlpha(isDark ? 50 : 14),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.accentColor.withAlpha(isDark ? 36 : 20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(widget.icon, size: 18, color: widget.accentColor),
            ),
            const SizedBox(height: 12),
            Text(
              widget.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: context.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.label,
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
    );
  }
}
