import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/auth/role_guard.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../services/auth_provider.dart';
import '../../../services/class_provider.dart';
import '../../../services/dashboard_stats_service.dart';
import '../../widgets/responsive_container.dart';

class UpcomingDeadlineCard extends StatefulWidget {
  final DashboardStatsService? statsService;
  final EdgeInsetsGeometry? margin;

  const UpcomingDeadlineCard({
    super.key,
    this.statsService,
    this.margin,
  });

  @override
  State<UpcomingDeadlineCard> createState() => _UpcomingDeadlineCardState();
}

class _UpcomingDeadlineCardState extends State<UpcomingDeadlineCard> {
  late final DashboardStatsService _statsService;
  List<DashboardDeadlineItem> _deadlines = [];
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
    _checkAndLoadDeadlines();
  }

  void _checkAndLoadDeadlines() {
    final classProvider = context.read<ClassProvider>();
    final activeClassId = classProvider.selectedClassId ??
        (classProvider.availableActiveClasses.length == 1
            ? classProvider.availableActiveClasses.first.id
            : null);

    if (activeClassId != _loadedClassId) {
      _loadDeadlines(activeClassId);
    }
  }

  Future<void> _loadDeadlines(String? classId) async {
    final reqId = ++_requestSeed;

    if (classId == null || classId.isEmpty || classId == 'default_class') {
      if (mounted && reqId == _requestSeed) {
        setState(() {
          _deadlines = [];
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
      final items = await _statsService.getUpcomingDeadlines(
        classId: classId,
        uid: uid,
        isStaff: isStaff,
      );
      if (!mounted || reqId != _requestSeed) return;
      setState(() {
        _deadlines = items;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || reqId != _requestSeed) return;
      setState(() => _isLoading = false);
    }
  }

  void _onDeadlineTapped(DashboardDeadlineItem item) {
    switch (item.type) {
      case DeadlineType.assignment:
        context.push('/assignments/${item.id}?classId=${item.classId}');
        break;
      case DeadlineType.pretest:
        context.push('/pretests/${item.id}?classId=${item.classId}&meetingId=${item.meetingId ?? ''}');
        break;
      case DeadlineType.posttest:
        context.push('/posttests/${item.id}?classId=${item.classId}&meetingId=${item.meetingId ?? ''}');
        break;
    }
  }

  String _formatDeadline(BuildContext context, DateTime dt) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat('d MMM yyyy, HH:mm', locale).format(dt);
  }

  String _formatRemaining(AppLocalizations l10n, Duration duration) {
    if (duration.inHours < 1) {
      return l10n.dashboardDeadlineRemainingMinutes(duration.inMinutes);
    } else if (duration.inHours < 24) {
      return l10n.dashboardDeadlineRemainingHours(duration.inHours);
    } else {
      return l10n.dashboardDeadlineRemainingDays(duration.inDays);
    }
  }

  String _deadlineTypeLabel(AppLocalizations l10n, DeadlineType type) {
    switch (type) {
      case DeadlineType.assignment:
        return l10n.deadlineTypeAssignment;
      case DeadlineType.pretest:
        return l10n.deadlineTypePretest;
      case DeadlineType.posttest:
        return l10n.deadlineTypePosttest;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final classProvider = context.watch<ClassProvider>();
    final activeClassId = classProvider.selectedClassId ??
        (classProvider.availableActiveClasses.length == 1
            ? classProvider.availableActiveClasses.first.id
            : null);

    if (activeClassId == null) {
      return const SizedBox.shrink();
    }

    if (activeClassId != _loadedClassId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && activeClassId != _loadedClassId) {
          _loadDeadlines(activeClassId);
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

    if (_deadlines.isEmpty) {
      final isDesktop = ResponsiveContainer.isDesktop(context);
      if (isDesktop) {
        final isDark = context.isDarkMode;
        return Container(
          margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(18),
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
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.success.withAlpha(22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppTheme.success,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.dashboardDeadlinesEmptyTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.dashboardDeadlinesEmptyDesc,
                      style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return Card(
        margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.success.withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppTheme.success,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.dashboardDeadlinesEmptyTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.dashboardDeadlinesEmptyDesc,
                      style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isDesktop = ResponsiveContainer.isDesktop(context);
    return Card(
      margin: widget.margin ?? const EdgeInsets.only(bottom: 16),
      elevation: isDesktop ? 0 : null,
      shape: isDesktop
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.borderColor, width: 1),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.alarm_rounded, color: AppTheme.warning, size: 20),
                const SizedBox(width: 8),
                Text(
                  l10n.dashboardUpcomingDeadlinesTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withAlpha(25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.dashboardDeadlinesUpcomingCount(_deadlines.length),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _deadlines.length,
              separatorBuilder: (_, _) => const Divider(height: 14),
              itemBuilder: (ctx, index) {
                final item = _deadlines[index];
                Color badgeColor;
                Color textColor;

                if (item.isUrgent) {
                  badgeColor = AppTheme.error.withAlpha(20);
                  textColor = AppTheme.error;
                } else if (item.isApproaching) {
                  badgeColor = AppTheme.warning.withAlpha(25);
                  textColor = AppTheme.warning;
                } else {
                  badgeColor = AppTheme.primary.withAlpha(15);
                  textColor = AppTheme.primary;
                }

                return InkWell(
                  onTap: () => _onDeadlineTapped(item),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _deadlineTypeLabel(l10n, item.type),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatDeadline(context, item.deadline),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _formatRemaining(l10n, item.timeRemaining),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: context.textSecondaryColor,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
