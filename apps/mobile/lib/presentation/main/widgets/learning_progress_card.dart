import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/auth/role_guard.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/auth_provider.dart';
import '../../../services/class_provider.dart';
import '../../../services/dashboard_stats_service.dart';

class LearningProgressCard extends StatefulWidget {
  final DashboardStatsService? statsService;

  const LearningProgressCard({
    super.key,
    this.statsService,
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
    if (classId == null || classId.isEmpty || classId == 'default_class') {
      if (mounted) {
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
        if (mounted && _loadedClassId == classId) {
          setState(() {
            _teacherStats = stats;
            _isLoading = false;
          });
        }
      } else {
        final stats = await _statsService.getStudentStats(classId: classId, uid: uid);
        if (mounted && _loadedClassId == classId) {
          setState(() {
            _studentStats = stats;
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted && _loadedClassId == classId) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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

    // Refresh jika classId berubah dari luar
    if (activeClassId != _loadedClassId && !_isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadStats(activeClassId);
      });
    }

    if (_isLoading) {
      return Card(
        margin: const EdgeInsets.only(bottom: 16),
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

    if (isStaff) {
      return _buildTeacherCard(context, _teacherStats ?? TeacherDashboardStats.empty());
    } else {
      return _buildStudentCard(context, _studentStats ?? StudentDashboardStats.empty());
    }
  }

  Widget _buildStudentCard(BuildContext context, StudentDashboardStats stats) {
    final percent = (stats.progress * 100).toInt();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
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
                  'Progres Pembelajaran',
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
                    label: 'Materi',
                    value: '${stats.completedMaterials}/${stats.totalMaterials}',
                    icon: Icons.menu_book_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: 'Kuis',
                    value: '${stats.completedQuizzes}/${stats.totalQuizzes}',
                    icon: Icons.quiz_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: 'Tugas',
                    value: '${stats.completedAssignments}/${stats.totalAssignments}',
                    icon: Icons.task_alt_rounded,
                  ),
                ),
                if (stats.averageScore != null) ...[
                  Container(height: 28, width: 1, color: context.borderColor),
                  Expanded(
                    child: _buildMiniStatItem(
                      context,
                      label: 'Rata-rata',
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

  Widget _buildTeacherCard(BuildContext context, TeacherDashboardStats stats) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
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
                    'Ringkasan Kelas',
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
                  child: const Text(
                    'Pengajar',
                    style: TextStyle(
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
                    label: 'Pertemuan',
                    value: '${stats.activeMeetingsCount}',
                    icon: Icons.event_note_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: 'Mahasiswa',
                    value: '${stats.activeStudentsCount}',
                    icon: Icons.people_alt_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: 'Evaluasi',
                    value: '${stats.totalEvaluationsCount}',
                    icon: Icons.quiz_rounded,
                  ),
                ),
                Container(height: 28, width: 1, color: context.borderColor),
                Expanded(
                  child: _buildMiniStatItem(
                    context,
                    label: 'Tugas',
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
