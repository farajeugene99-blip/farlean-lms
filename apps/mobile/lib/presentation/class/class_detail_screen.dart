import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/app_user.dart';
import '../../models/assignment.dart';
import '../../models/assignment_submission.dart';
import '../../models/class_group.dart';
import '../../models/class_member.dart';
import '../../models/classroom.dart';
import '../../models/content_status.dart';
import '../../models/meeting.dart';
import '../../repositories/assignment_repository.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/class_repository.dart';
import '../../repositories/group_repository.dart';
import '../../repositories/meeting_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/class_provider.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../meeting/create_meeting_dialog.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';
import '../widgets/web_smooth_scroll.dart';
import 'create_assignment_dialog.dart';
import 'group_form_dialog.dart';
import 'widgets/class_attendance_tab.dart';

class ClassDetailScreen extends StatefulWidget {
  final String classId;
  final ClassRepository? classRepository;
  final MeetingRepository? meetingRepository;
  final GroupRepository? groupRepository;
  final AssignmentRepository? assignmentRepository;
  final AttendanceRepository? attendanceRepository;

  const ClassDetailScreen({
    super.key,
    required this.classId,
    this.classRepository,
    this.meetingRepository,
    this.groupRepository,
    this.assignmentRepository,
    this.attendanceRepository,
  });

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen>
    with SingleTickerProviderStateMixin {
  final WebSmoothScrollController _webContentScrollController =
      WebSmoothScrollController();
  final WebSmoothScrollController _gradebookScrollController =
      WebSmoothScrollController();
  final WebSmoothScrollController _membersScrollController =
      WebSmoothScrollController();
  late final ClassRepository _classRepository;
  late final MeetingRepository _meetingRepository;
  late final GroupRepository _groupRepository;
  late final AssignmentRepository _assignmentRepository;
  late final AttendanceRepository _attendanceRepository;
  late final TabController _tabController;

  final TextEditingController _memberSearchController = TextEditingController();
  String _memberSearchQuery = '';

  Classroom? _classroom;
  List<Meeting> _meetings = [];
  List<ClassMember> _members = [];
  List<ClassGroup> _groups = [];
  List<Assignment> _assignments = [];
  Map<String, AssignmentSubmission> _classSubmissions = {};
  Map<String, double> _classPretestScores = {};
  Map<String, double> _classPosttestScores = {};
  Map<String, double> _studentPersonalScores = {};
  String? _selectedMeetingId;
  int _gradebookPage = 0;
  static const int _pageSize = 50;
  int _memberSubTab = 0;
  int _meetingsSubTab = 0;

  bool _isLoading = true;
  String? _errorMessage;
  bool _isPendingMember = false;

  @override
  void initState() {
    super.initState();
    _classRepository = widget.classRepository ?? ClassRepository();
    _meetingRepository = widget.meetingRepository ?? MeetingRepository();
    _groupRepository = widget.groupRepository ?? GroupRepository();
    _assignmentRepository =
        widget.assignmentRepository ?? AssignmentRepository();
    _attendanceRepository =
        widget.attendanceRepository ?? AttendanceRepository();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAllData();
  }

  @override
  void dispose() {
    _webContentScrollController.dispose();
    _gradebookScrollController.dispose();
    _membersScrollController.dispose();
    _memberSearchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  String? _getTeacherName(Classroom classroom) {
    if (_members.isEmpty) return null;
    final teacher = _members.cast<ClassMember?>().firstWhere(
      (m) => m?.uid == classroom.teacherId,
      orElse: () => _members.cast<ClassMember?>().firstWhere(
        (m) => m?.accountType == AccountType.dosen,
        orElse: () => null,
      ),
    );
    return teacher?.displayName;
  }

  Future<void> _loadAllData({bool isSoftRefresh = false}) async {
    if (!isSoftRefresh && _classroom == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _isPendingMember = false;
      });
    }

    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isAdmin = RoleGuard.canAccessAdmin(authProvider.appUser);
    final uid = authProvider.firebaseUser?.uid ?? '';

    try {
      Classroom? classroom = _classroom;
      try {
        classroom ??= await _classRepository.getClass(widget.classId);
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('permission-denied') && uid.isNotEmpty) {
          final myMember = await _classRepository.getMyMembership(
            widget.classId,
            uid,
          );
          if (myMember?.status == MemberStatus.pending) {
            if (mounted) {
              setState(() {
                _isPendingMember = true;
                _isLoading = false;
              });
            }
            return;
          }
        }
        rethrow;
      }

      if (classroom == null) {
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          setState(() {
            _errorMessage = l10n.classNotFound;
            _isLoading = false;
          });
        }
        return;
      }

      // Hitung otorisasi lokal: hanya pemilik kelas yang dianggap Guru pengajar di kelas ini
      final isClassTeacher = (classroom.teacherId == uid && isStaff) || isAdmin;

      // Subkoleksi diisolasi per blok try-catch agar kegagalan parsial
      // tidak membatalkan render kelas utama (Masalah B)
      List<Meeting> meetings = _meetings;
      try {
        meetings = await _meetingRepository.getMeetingsByClass(
          widget.classId,
          isStaff: isClassTeacher,
        );
      } catch (e) {
        debugPrint('Catatan getMeetingsByClass di ClassDetail: $e');
      }

      List<ClassMember> members = _members;
      try {
        members = await _classRepository.getClassMembers(widget.classId);
        members.sort((a, b) {
          if (a.status == MemberStatus.pending &&
              b.status != MemberStatus.pending) {
            return -1;
          }
          if (a.status != MemberStatus.pending &&
              b.status == MemberStatus.pending) {
            return 1;
          }
          return a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          );
        });
      } catch (e) {
        debugPrint('Catatan getClassMembers di ClassDetail: $e');
      }

      List<ClassGroup> groups = _groups;
      try {
        groups = await _groupRepository.getGroups(widget.classId);
      } catch (e) {
        debugPrint('Catatan getGroups di ClassDetail: $e');
      }

      List<Assignment> assignments = _assignments;
      try {
        assignments = await _assignmentRepository.getAssignmentsByClass(
          widget.classId,
        );
      } catch (e) {
        debugPrint('Catatan getAssignmentsByClass di ClassDetail: $e');
      }

      Map<String, AssignmentSubmission> submissionsMap = _classSubmissions;
      if (isClassTeacher && assignments.isNotEmpty) {
        try {
          final subLists = await Future.wait(
            assignments.map(
              (a) => _assignmentRepository.getAllSubmissions(
                classId: widget.classId,
                assignmentId: a.id,
              ),
            ),
          );
          final Map<String, AssignmentSubmission> freshMap = {};
          for (int i = 0; i < assignments.length; i++) {
            final a = assignments[i];
            for (final s in subLists[i]) {
              freshMap['${a.id}_${s.id}'] = s;
            }
          }
          submissionsMap = freshMap;
        } catch (e) {
          debugPrint('Catatan prefetch submissions di ClassDetail: $e');
        }
      }

      Map<String, double> preScores = {};
      Map<String, double> postScores = {};
      Map<String, double> personalScores = {};

      if (isClassTeacher) {
        try {
          preScores = await _classRepository.getClassPretestScores(
            widget.classId,
          );
          postScores = await _classRepository.getClassPosttestScores(
            widget.classId,
          );
        } catch (e) {
          debugPrint('Catatan getClassScores di ClassDetail: $e');
        }
      } else if (uid.isNotEmpty) {
        try {
          personalScores = await _classRepository.getStudentScores(
            classId: widget.classId,
            uid: uid,
          );
        } catch (e) {
          debugPrint('Catatan getStudentScores di ClassDetail: $e');
        }
      }

      if (mounted) {
        setState(() {
          _classroom = classroom;
          _meetings = meetings;
          _members = members;
          _groups = groups;
          _assignments = assignments;
          _classSubmissions = submissionsMap;
          _classPretestScores = preScores;
          _classPosttestScores = postScores;
          _studentPersonalScores = personalScores;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          if (_classroom == null) {
            _errorMessage = l10n.classDetailLoadFailed(e.toString());
          }
          _isLoading = false;
        });
        if (_classroom != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.classDetailLoadFailed(e.toString())),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showCreateMeetingDialog() async {
    final l10n = AppLocalizations.of(context);
    final outerMessenger = ScaffoldMessenger.of(context);

    final formData = await showDialog<MeetingFormData>(
      context: context,
      builder: (ctx) => CreateMeetingDialog(
        initialNumber: _meetings.length + 1,
        submitButtonText: l10n.classSaveMeetingBtn,
      ),
    );

    if (formData != null && mounted) {
      try {
        final meeting = Meeting(
          id: '',
          classId: widget.classId,
          number: formData.number,
          title: formData.title,
          date: DateTime.now(),
          status: ContentStatus.draft,
        );
        await _meetingRepository.createMeeting(meeting);
        if (mounted) {
          _loadAllData();
        }
      } catch (e) {
        outerMessenger.showSnackBar(
          SnackBar(
            content: Text(l10n.meetingActionFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _confirmArchiveClass() async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.classArchiveConfirmTitle),
        content: Text(l10n.classArchiveConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.warning),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.classArchiveBtn),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final classProvider = context.read<ClassProvider>();
        await classProvider.archiveClass(widget.classId);
        setState(() {
          _classroom = _classroom?.copyWith(status: 'Archived');
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.classArchiveSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.classArchiveFailed(e.toString())),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmReactivateClass() async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.classReactivateConfirmTitle),
        content: Text(l10n.classReactivateConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.classReactivateBtn),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final classProvider = context.read<ClassProvider>();
        await classProvider.reactivateClass(widget.classId);
        setState(() {
          _classroom = _classroom?.copyWith(status: 'Active');
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.classReactivateSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.classReactivateFailed(e.toString())),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return Scaffold(body: LoadingIndicator(message: l10n.classDetailLoading));
    }

    if (_isPendingMember) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.classDetailTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.hourglass_top_rounded,
                    size: 48,
                    color: AppTheme.warning,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.classPendingTitle,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.classPendingBody,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.textSecondaryColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: Text(l10n.classPendingBackBtn),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_errorMessage != null || _classroom == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.classDetailTitle)),
        body: ErrorView(
          message: _errorMessage ?? l10n.classNotFound,
          onRetry: _loadAllData,
        ),
      );
    }

    final classroom = _classroom!;
    final authProvider = context.watch<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isOwner =
        isStaff && classroom.teacherId == authProvider.firebaseUser?.uid;
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final teacherName = _getTeacherName(classroom);

    final statusLower = classroom.status.toLowerCase();
    final Color statusColor = classroom.isActive
        ? context.successAccent
        : (statusLower == 'archived'
              ? context.textSecondaryColor
              : context.warningAccent);

    final List<Widget> desktopHeaderActions = [
      _buildCodeChip(classroom, l10n),
      if (isOwner && classroom.isActive)
        OutlinedButton.icon(
          onPressed: _confirmArchiveClass,
          icon: const Icon(Icons.archive_outlined, size: 17),
          label: Text(l10n.classArchiveTooltip),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.textPrimaryColor,
            side: BorderSide(color: context.borderColor),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      if (isOwner && !classroom.isActive)
        OutlinedButton.icon(
          onPressed: _confirmReactivateClass,
          icon: const Icon(Icons.unarchive_outlined, size: 17),
          label: Text(l10n.classReactivateTooltip),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.textPrimaryColor,
            side: BorderSide(color: context.borderColor),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      IconButton(
        icon: const Icon(Icons.refresh_rounded),
        tooltip: l10n.meetingRefreshTooltip,
        onPressed: _loadAllData,
      ),
      if (isOwner &&
          classroom.isActive &&
          _tabController.index == 0 &&
          _meetingsSubTab == 0)
        AppLiquidGlassButton(
          onPressed: _showCreateMeetingDialog,
          icon: Icons.add_rounded,
          label: l10n.meetingAddFab,
          isPrimary: true,
        ),
      if (isOwner &&
          classroom.isActive &&
          _tabController.index == 0 &&
          _meetingsSubTab == 1)
        AppLiquidGlassButton(
          onPressed: _showCreateAssignmentDialog,
          icon: Icons.add_task_rounded,
          label: l10n.assignmentCreateBtn,
          isPrimary: true,
        ),
      if (isOwner && _tabController.index == 3 && _memberSubTab == 1)
        AppLiquidGlassButton(
          onPressed: _showCreateGroupDialog,
          icon: Icons.group_add_rounded,
          label: l10n.groupsCreateBtn,
          isPrimary: true,
        ),
    ];

    final tabBarView = TabBarView(
      controller: _tabController,
      children: [
        _buildMeetingsTab(isOwner),
        _buildGradebookTab(isOwner, isStaff),
        ClassAttendanceTab(
          classroom: classroom,
          meetings: _meetings,
          members: _members,
          isOwner: isOwner,
          isStaff: isStaff,
          currentUid: authProvider.firebaseUser?.uid ?? '',
          attendanceRepository: _attendanceRepository,
        ),
        _buildMembersTab(isOwner, isStaff),
      ],
    );

    return Scaffold(
      backgroundColor: isDesktop ? context.backgroundColor : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(
                classroom.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (isOwner && classroom.isActive)
                  IconButton(
                    icon: const Icon(Icons.archive_outlined),
                    tooltip: l10n.classArchiveTooltip,
                    onPressed: _confirmArchiveClass,
                  ),
                if (isOwner && !classroom.isActive)
                  IconButton(
                    icon: const Icon(Icons.unarchive_outlined),
                    tooltip: l10n.classReactivateTooltip,
                    onPressed: _confirmReactivateClass,
                  ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: l10n.meetingRefreshTooltip,
                  onPressed: _loadAllData,
                ),
                const SizedBox(width: 8),
              ],
            ),
      floatingActionButton:
          (!isDesktop &&
              isOwner &&
              classroom.isActive &&
              _tabController.index == 0)
          ? FloatingActionButton.extended(
              onPressed: _showCreateMeetingDialog,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.meetingAddFab),
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: isDesktop
          ? AppAtmosphericSkyBackdrop(
              child: ResponsiveContainer.content(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DesktopSubpageHeader(
                      title: classroom.name,
                      badgeLabel: classroom.status,
                      badgeColor: statusColor,
                      subtitle: [
                        if (teacherName != null && teacherName.isNotEmpty)
                          'Dosen: $teacherName',
                        l10n.classMemberCount(_members.length),
                        l10n.classMeetingCount(_meetings.length),
                      ].join('  •  '),
                      actions: desktopHeaderActions,
                    ),
                    if (classroom.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 4, 28, 4),
                        child: Text(
                          classroom.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: context.textSecondaryColor),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: context.solidContentColor,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusLg),
                          border: Border.all(
                            color: context.borderColor,
                            width: 1,
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TabBar(
                            controller: _tabController,
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            dividerColor: Colors.transparent,
                            indicatorWeight: 2.5,
                            tabs: [
                              Tab(
                                icon: const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 18,
                                ),
                                text: l10n.classTabMeetings,
                              ),
                              Tab(
                                icon: const Icon(
                                  Icons.analytics_outlined,
                                  size: 18,
                                ),
                                text: l10n.classTabGrades,
                              ),
                              Tab(
                                icon: const Icon(
                                  Icons.how_to_reg_rounded,
                                  size: 18,
                                ),
                                text: l10n.classTabAttendance,
                              ),
                              Tab(
                                icon: const Icon(
                                  Icons.people_alt_rounded,
                                  size: 18,
                                ),
                                text: l10n.classTabMembers,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: tabBarView),
                  ],
                ),
              ),
            )
          : NestedScrollView(
              headerSliverBuilder:
                  (BuildContext context, bool innerBoxIsScrolled) {
                    return [
                      SliverToBoxAdapter(
                        child: _buildHeaderCard(
                          classroom,
                          isStaff,
                          isOwner,
                          l10n,
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _SliverTabBarDelegate(
                          TabBar(
                            controller: _tabController,
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            tabs: [
                              Tab(
                                icon: const Icon(Icons.calendar_month_rounded),
                                text: l10n.classTabMeetings,
                              ),
                              Tab(
                                icon: const Icon(Icons.analytics_outlined),
                                text: l10n.classTabGrades,
                              ),
                              Tab(
                                icon: const Icon(Icons.how_to_reg_rounded),
                                text: l10n.classTabAttendance,
                              ),
                              Tab(
                                icon: const Icon(Icons.people_alt_rounded),
                                text: l10n.classTabMembers,
                              ),
                            ],
                          ),
                          backgroundColor: context.surfaceColor,
                        ),
                      ),
                    ];
                  },
              body: tabBarView,
            ),
    );
  }

  Widget _buildCodeChip(Classroom classroom, AppLocalizations l10n) {
    final isDark = context.isDarkMode;
    final accent = context.primaryAccent;
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: classroom.code));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.classCodeCopied(classroom.code)),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withAlpha(isDark ? 32 : 20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent.withAlpha(isDark ? 90 : 40)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.key_rounded, size: 14, color: accent),
            const SizedBox(width: 6),
            Text(
              classroom.code,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: accent,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.copy_rounded, size: 14, color: accent),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(
    Classroom classroom,
    bool isStaff,
    bool isOwner,
    AppLocalizations l10n,
  ) {
    final teacherName = _getTeacherName(classroom);

    return Container(
      padding: const EdgeInsets.all(16),
      color: context.surfaceColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  classroom.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              _buildStatusBadge(classroom.status),
            ],
          ),
          if (teacherName != null && teacherName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.school_outlined,
                  size: 16,
                  color: context.primaryAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Dosen: $teacherName',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.textSecondaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          if (classroom.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              classroom.description,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildCodeChip(classroom, l10n),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.classMemberCount(_members.length),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                    ),
                  ),
                  Text(
                    l10n.classMeetingCount(_meetings.length),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMeetingsTab(bool isOwner) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);

    final segmented = SegmentedButton<int>(
      segments: [
        ButtonSegment<int>(
          value: 0,
          label: Text('${_meetings.length} ${l10n.classTabMeetings}'),
          icon: const Icon(Icons.calendar_month_rounded, size: 16),
        ),
        ButtonSegment<int>(
          value: 1,
          label: Text(l10n.assignmentCount(_assignments.length)),
          icon: const Icon(Icons.assignment_rounded, size: 16),
        ),
      ],
      selected: {_meetingsSubTab},
      onSelectionChanged: (set) {
        setState(() => _meetingsSubTab = set.first);
      },
    );

    return Column(
      children: [
        Padding(
          padding: isDesktop
              ? const EdgeInsets.fromLTRB(28, 16, 28, 6)
              : const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: isDesktop
              ? Align(alignment: Alignment.centerLeft, child: segmented)
              : Row(children: [Expanded(child: segmented)]),
        ),
        Expanded(
          child: _meetingsSubTab == 1
              ? _buildAssignmentsList(isOwner)
              : _buildMeetingsList(isOwner),
        ),
      ],
    );
  }

  Widget _buildMeetingsList(bool isOwner) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;

    if (_meetings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 48,
                color: context.textSecondaryColor.withAlpha(128),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.meetingEmptyTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                isOwner
                    ? l10n.classEmptyMeetingOwnerDesc
                    : l10n.classEmptyMeetingStudentDesc,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (isOwner && _classroom?.isActive == true) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _showCreateMeetingDialog,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.classCreateMeetingBtn),
                ),
              ],
            ],
          ),
        ),
      );
    }

    Widget buildMeetingTile(Meeting meeting) {
      final accent = context.primaryAccent;
      final content = ListTile(
        contentPadding: isDesktop
            ? const EdgeInsets.symmetric(horizontal: 18, vertical: 10)
            : null,
        leading: CircleAvatar(
          backgroundColor: accent.withAlpha(isDark ? 36 : 25),
          child: Text(
            '${meeting.number}',
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          meeting.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _buildModuleIcon(Icons.quiz_outlined, meeting.pretestId != null),
              _buildModuleIcon(
                Icons.menu_book_rounded,
                meeting.materiId != null,
              ),
              _buildModuleIcon(
                Icons.play_circle_outline_rounded,
                meeting.videoId != null,
              ),
              _buildModuleIcon(
                Icons.assignment_turned_in_rounded,
                meeting.posttestId != null,
              ),
              _buildModuleIcon(
                Icons.task_alt_rounded,
                meeting.assignmentId != null,
              ),
            ],
          ),
        ),
        trailing: _buildStatusBadge(meeting.status.value),
        onTap: isDesktop
            ? null
            : () async {
                await context.push('/meetings/${meeting.id}', extra: meeting);
                _loadAllData();
              },
      );

      return RepaintBoundary(
        child: !isDesktop
            ? Card(child: content)
            : DesktopHoverSurface(
                borderRadius: 16,
                accentColor: accent,
                onTap: () async {
                  await context.push('/meetings/${meeting.id}', extra: meeting);
                  _loadAllData();
                },
                child: content,
              ),
      );
    }

    if (isDesktop) {
      final rowCount = (_meetings.length / 2).ceil();
      return WebSmoothScroll(
        controller: _webContentScrollController,
        child: ListView.separated(
          controller: kIsWeb && isDesktop ? _webContentScrollController : null,
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
          itemCount: rowCount,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, rowIndex) {
            final leftIndex = rowIndex * 2;
            final rightIndex = leftIndex + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: buildMeetingTile(_meetings[leftIndex])),
                const SizedBox(width: 16),
                Expanded(
                  child: rightIndex < _meetings.length
                      ? buildMeetingTile(_meetings[rightIndex])
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      );
    }

    return WebSmoothScroll(
      controller: _webContentScrollController,
      child: ListView.separated(
        controller: kIsWeb && isDesktop ? _webContentScrollController : null,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: _meetings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => buildMeetingTile(_meetings[index]),
      ),
    );
  }

  // ============================================================================
  // SUBTAB TUGAS (FITUR D)
  // ============================================================================

  Widget _buildAssignmentsList(bool isOwner) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;

    if (_assignments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.assignment_outlined,
                size: 48,
                color: context.textSecondaryColor.withAlpha(128),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.assignmentEmptyTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.assignmentEmptyDesc,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (isOwner && _classroom?.isActive == true) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _showCreateAssignmentDialog,
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(l10n.assignmentCreateBtn),
                ),
              ],
            ],
          ),
        ),
      );
    }

    Widget buildAssignmentTile(Assignment assignment) {
      final deadlineStr = DateFormatter.formatWib(assignment.deadline);
      final isPast = DateTime.now().isAfter(assignment.deadline);
      final accent = assignment.isGroupAssignment
          ? context.secondaryAccent
          : context.primaryAccent;
      final errorAccent = context.errorAccent;

      final tile = ListTile(
        contentPadding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 18 : 16,
          vertical: isDesktop ? 10 : 6,
        ),
        leading: CircleAvatar(
          backgroundColor: accent.withAlpha(isDark ? 36 : 25),
          child: Icon(
            assignment.isGroupAssignment
                ? Icons.groups_rounded
                : Icons.person_rounded,
            color: accent,
            size: 20,
          ),
        ),
        title: Text(
          assignment.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 14,
                  color: context.textSecondaryColor,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    deadlineStr,
                    style: TextStyle(
                      fontSize: 11,
                      color: isPast ? errorAccent : context.textSecondaryColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(isDark ? 32 : 20),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    assignment.isGroupAssignment
                        ? l10n.assignmentGroupBadge
                        : l10n.assignmentIndividualBadge,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
                if (isPast)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: errorAccent.withAlpha(isDark ? 32 : 20),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      l10n.assignmentStatusLate.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: errorAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        trailing: isOwner
            ? PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: context.textSecondaryColor,
                  size: 20,
                ),
                onSelected: (val) {
                  if (val == 'edit') _showEditAssignmentDialog(assignment);
                  if (val == 'delete') _confirmDeleteAssignment(assignment);
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Ubah Tugas'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: errorAccent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.meetingDeleteAction,
                          style: TextStyle(color: errorAccent),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : const Icon(Icons.arrow_forward_ios_rounded, size: 14),
        onTap: isDesktop
            ? null
            : () async {
                await context.push(
                  '/assignments/${assignment.id}?classId=${widget.classId}',
                  extra: assignment,
                );
                _loadAllData();
              },
      );

      return RepaintBoundary(
        child: !isDesktop
            ? Card(
                elevation: 0.5,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: context.borderColor),
                ),
                child: tile,
              )
            : DesktopHoverSurface(
                borderRadius: 16,
                accentColor: accent,
                onTap: () async {
                  await context.push(
                    '/assignments/${assignment.id}?classId=${widget.classId}',
                    extra: assignment,
                  );
                  _loadAllData();
                },
                child: tile,
              ),
      );
    }

    if (isDesktop) {
      final rowCount = (_assignments.length / 2).ceil();
      return WebSmoothScroll(
        controller: _webContentScrollController,
        child: ListView.separated(
          controller: kIsWeb && isDesktop ? _webContentScrollController : null,
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
          itemCount: rowCount,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, rowIndex) {
            final leftIndex = rowIndex * 2;
            final rightIndex = leftIndex + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: buildAssignmentTile(_assignments[leftIndex])),
                const SizedBox(width: 16),
                Expanded(
                  child: rightIndex < _assignments.length
                      ? buildAssignmentTile(_assignments[rightIndex])
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      );
    }

    return WebSmoothScroll(
      controller: _webContentScrollController,
      child: ListView.separated(
        controller: kIsWeb && isDesktop ? _webContentScrollController : null,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount:
            _assignments.length +
            (isOwner && _classroom?.isActive == true ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (isOwner && _classroom?.isActive == true && index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text(
                    '${_assignments.length} ${l10n.tabAssignments}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: context.textSecondaryColor),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _showCreateAssignmentDialog,
                    icon: const Icon(Icons.add_task_rounded, size: 16),
                    label: Text(l10n.assignmentCreateBtn),
                    style: ElevatedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            );
          }

          final assignmentIndex = (isOwner && _classroom?.isActive == true)
              ? index - 1
              : index;
          return buildAssignmentTile(_assignments[assignmentIndex]);
        },
      ),
    );
  }

  Future<void> _showCreateAssignmentDialog() async {
    final formData = await showDialog<AssignmentFormData>(
      context: context,
      builder: (ctx) => CreateAssignmentDialog(classId: widget.classId),
    );

    if (formData != null && mounted) {
      try {
        final newAssignment = Assignment(
          id: '',
          classId: widget.classId,
          title: formData.title,
          instructions: formData.instructions,
          deadline: formData.deadline,
          isGroupAssignment: formData.isGroup,
          allowLateSubmission: formData.allowLate,
          meetingId: formData.meetingId,
          attachmentUrl: formData.attachmentUrl,
          attachmentFileName: formData.attachmentFileName,
          attachmentFileSize: formData.attachmentFileSize,
        );
        await _assignmentRepository.createAssignment(newAssignment);
        if (mounted) {
          _loadAllData(isSoftRefresh: true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditAssignmentDialog(Assignment assignment) async {
    final hasSubmissions = await _assignmentRepository.hasSubmissions(
      widget.classId,
      assignment.id,
    );
    if (!mounted) return;

    final formData = await showDialog<AssignmentFormData>(
      context: context,
      builder: (ctx) => AssignmentFormDialog(
        initialAssignment: assignment,
        hasSubmissions: hasSubmissions,
        classId: widget.classId,
      ),
    );

    if (formData != null && mounted) {
      try {
        final updated = assignment.copyWith(
          title: formData.title,
          instructions: formData.instructions,
          deadline: formData.deadline,
          allowLateSubmission: formData.allowLate,
          isGroupAssignment: formData.isGroup,
          meetingId: formData.meetingId,
          clearMeetingId: formData.meetingId == null,
          attachmentUrl: formData.attachmentUrl,
          attachmentFileName: formData.attachmentFileName,
          attachmentFileSize: formData.attachmentFileSize,
          clearAttachment: formData.attachmentUrl == null,
        );
        await _assignmentRepository.updateAssignment(
          updated,
          previousMeetingId: assignment.meetingId,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tugas berhasil diperbarui.'),
              backgroundColor: AppTheme.success,
            ),
          );
          _loadAllData(isSoftRefresh: true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteAssignment(Assignment assignment) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.assignmentDeleteConfirmTitle),
        content: Text(l10n.assignmentDeleteConfirmDesc(assignment.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.meetingDeleteAction),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _assignmentRepository.deleteAssignment(
          widget.classId,
          assignment.id,
          meetingId: assignment.meetingId,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.assignmentDeleteSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
          _loadAllData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Widget _buildGradebookTab(bool isOwner, bool isStaff) {
    final l10n = AppLocalizations.of(context);
    if (!isOwner && isStaff) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_person_outlined,
                  size: 48,
                  color: AppTheme.warning,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.classGradebookRestrictedTitle,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.classGradebookRestrictedBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.textSecondaryColor,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!isOwner && !isStaff) {
      return _buildStudentPersonalGradebook();
    }
    return _buildTeacherGradebook();
  }

  Widget _buildTeacherGradebook() {
    final l10n = AppLocalizations.of(context);
    final studentMembers = _members
        .where(
          (m) =>
              m.accountType == AccountType.mahasiswa &&
              m.status == MemberStatus.active,
        )
        .toList();

    if (studentMembers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.analytics_outlined,
                size: 48,
                color: context.textSecondaryColor.withAlpha(128),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.classGradebookNoStudents,
                style: TextStyle(color: context.textSecondaryColor),
              ),
            ],
          ),
        ),
      );
    }

    Meeting? selectedMeeting;
    Assignment? selectedAssignment;

    if (_selectedMeetingId != null) {
      if (_selectedMeetingId!.startsWith('assignment_')) {
        final assignId = _selectedMeetingId!.replaceFirst('assignment_', '');
        for (final a in _assignments) {
          if (a.id == assignId) {
            selectedAssignment = a;
            break;
          }
        }
      } else {
        for (final m in _meetings) {
          if (m.id == _selectedMeetingId) {
            selectedMeeting = m;
            break;
          }
        }
      }
    }

    int preSubmittedCount = 0;
    double preTotalScore = 0;
    int postSubmittedCount = 0;
    double postTotalScore = 0;

    int assignSubmittedCount = 0;
    int assignGradedCount = 0;
    double assignTotalScore = 0;

    for (final member in studentMembers) {
      if (selectedMeeting != null) {
        if (selectedMeeting.pretestId != null) {
          final s =
              _classPretestScores['${selectedMeeting.pretestId}_${member.uid}'];
          if (s != null) {
            preSubmittedCount++;
            preTotalScore += s;
          }
        }
        if (selectedMeeting.posttestId != null) {
          final s =
              _classPosttestScores['${selectedMeeting.posttestId}_${member.uid}'];
          if (s != null) {
            postSubmittedCount++;
            postTotalScore += s;
          }
        }
      } else if (selectedAssignment != null) {
        AssignmentSubmission? sub;
        if (selectedAssignment.isGroupAssignment) {
          if (member.groupId != null && member.groupId!.isNotEmpty) {
            sub =
                _classSubmissions['${selectedAssignment.id}_group_${member.groupId}'];
          }
        } else {
          sub = _classSubmissions['${selectedAssignment.id}_${member.uid}'];
        }

        if (sub != null) {
          assignSubmittedCount++;
          if (sub.status == SubmissionStatus.graded && sub.score != null) {
            assignGradedCount++;
            assignTotalScore += sub.score!;
          }
        }
      }
    }

    final preAvg = preSubmittedCount > 0
        ? (preTotalScore / preSubmittedCount).toStringAsFixed(1)
        : '-';
    final postAvg = postSubmittedCount > 0
        ? (postTotalScore / postSubmittedCount).toStringAsFixed(1)
        : '-';
    final assignAvg = assignGradedCount > 0
        ? (assignTotalScore / assignGradedCount).toStringAsFixed(1)
        : '-';

    final totalStudents = studentMembers.length;
    final totalPages = (totalStudents / _pageSize).ceil();
    final safePage = _gradebookPage.clamp(
      0,
      totalPages > 0 ? totalPages - 1 : 0,
    );
    final startIndex = safePage * _pageSize;
    final pagedMembers = studentMembers
        .skip(startIndex)
        .take(_pageSize)
        .toList();
    final endIndex = (startIndex + pagedMembers.length);

    final isDesktop = ResponsiveContainer.isDesktop(context);
    final purpleAccent = context.primaryAccent;

    return WebSmoothScroll(
      controller: _gradebookScrollController,
      child: ListView(
        controller: kIsWeb && isDesktop ? _gradebookScrollController : null,
        padding: isDesktop
            ? const EdgeInsets.fromLTRB(28, 12, 28, 32)
            : const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: context.solidContentColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: context.strongBorderColor.withValues(alpha: 0.38),
                width: 1.1,
              ),
            ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: _selectedMeetingId,
              isExpanded: true,
              hint: Text(
                l10n.classGradebookAllMeetingsHint,
                style: const TextStyle(fontSize: 13),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    l10n.classGradebookAllMeetingsHint,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ..._meetings.map(
                  (m) => DropdownMenuItem<String?>(
                    value: m.id,
                    child: Text(
                      l10n.classMeetingNumberTitle(m.number, m.title),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                ..._assignments.map(
                  (a) => DropdownMenuItem<String?>(
                    value: 'assignment_${a.id}',
                    child: Text(
                      '${a.isGroupAssignment ? "[Kelompok] " : "[Tugas] "}${a.title}',
                      style: const TextStyle(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (val) {
                setState(() {
                  _selectedMeetingId = val;
                  _gradebookPage = 0;
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (selectedMeeting != null) ...[
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: l10n.classKpiPretestAvg,
                  value: preAvg,
                  subtitle: l10n.classKpiSubCount(
                    preSubmittedCount,
                    totalStudents,
                  ),
                  color: context.secondaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildKpiCard(
                  title: l10n.classKpiPosttestAvg,
                  value: postAvg,
                  subtitle: l10n.classKpiSubCount(
                    postSubmittedCount,
                    totalStudents,
                  ),
                  color: purpleAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ] else if (selectedAssignment != null) ...[
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: 'Rata-rata Nilai Tugas',
                  value: assignAvg,
                  subtitle:
                      '$assignGradedCount dari $totalStudents mahasiswa dinilai',
                  color: context.primaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildKpiCard(
                  title: 'Terkumpul',
                  value: '$assignSubmittedCount',
                  subtitle:
                      '$assignSubmittedCount dari $totalStudents telah mengumpulkan',
                  color: context.successAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: l10n.classKpiTotalMeetings,
                  value: '${_meetings.length}',
                  subtitle: l10n.classKpiQuizModulesCount(
                    _meetings
                        .where(
                          (m) => m.pretestId != null || m.posttestId != null,
                        )
                        .length,
                  ),
                  color: context.primaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildKpiCard(
                  title: l10n.classKpiTotalStudents,
                  value: '$totalStudents',
                  subtitle: l10n.classKpiEnrolledDesc,
                  color: context.successAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: context.solidContentColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: context.borderColor, width: 1.1),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.classPaginationInfo(
                    totalStudents > 0 ? startIndex + 1 : 0,
                    endIndex,
                    totalStudents,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondaryColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: safePage > 0
                    ? () => setState(() => _gradebookPage = safePage - 1)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                '${safePage + 1}/$totalPages',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: safePage < totalPages - 1
                    ? () => setState(() => _gradebookPage = safePage + 1)
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        ...pagedMembers.map((member) {
          double? preScore;
          double? postScore;
          if (selectedMeeting != null) {
            if (selectedMeeting.pretestId != null) {
              preScore =
                  _classPretestScores['${selectedMeeting.pretestId}_${member.uid}'];
            }
            if (selectedMeeting.posttestId != null) {
              postScore =
                  _classPosttestScores['${selectedMeeting.posttestId}_${member.uid}'];
            }
          }

          return Card(
            color: context.solidContentColor,
            margin: const EdgeInsets.only(bottom: 8),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              side: BorderSide(color: context.borderColor, width: 1.1),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppTheme.primary.withAlpha(20),
                        child: Text(
                          member.displayName.isNotEmpty
                              ? member.displayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          member.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Text(
                          member.accountType.name,
                          style: TextStyle(
                            fontSize: 10,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (selectedAssignment != null)
                    _buildAssignmentStatusChip(
                      assignment: selectedAssignment,
                      student: member,
                    )
                  else if (selectedMeeting != null)
                    Row(
                      children: [
                        Expanded(
                          child: _buildScoreChip(
                            label: l10n.meetingModulePretest,
                            hasModule: selectedMeeting.pretestId != null,
                            score: preScore,
                            accentColor: AppTheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildScoreChip(
                            label: l10n.meetingModulePosttest,
                            hasModule: selectedMeeting.posttestId != null,
                            score: postScore,
                            accentColor: context.primaryAccent,
                          ),
                        ),
                      ],
                    )
                  else
                    Builder(
                      builder: (context) {
                        int doneCount = 0;
                        int totalModules = 0;
                        final List<Widget> summaryChips = [];

                        for (final m in _meetings) {
                          if (m.pretestId != null) {
                            totalModules++;
                            final s =
                                _classPretestScores['${m.pretestId}_${member.uid}'];
                            if (s != null) {
                              doneCount++;
                              summaryChips.add(
                                _buildMiniSummaryChip(
                                  'P${m.number} Pre',
                                  s,
                                  AppTheme.secondary,
                                ),
                              );
                            }
                          }
                          if (m.posttestId != null) {
                            totalModules++;
                            final s =
                                _classPosttestScores['${m.posttestId}_${member.uid}'];
                            if (s != null) {
                              doneCount++;
                              summaryChips.add(
                                _buildMiniSummaryChip(
                                  'P${m.number} Post',
                                  s,
                                  context.primaryAccent,
                                ),
                              );
                            }
                          }
                        }

                        // Ringkasan tugas
                        for (final a in _assignments) {
                          AssignmentSubmission? sub;
                          if (a.isGroupAssignment) {
                            if (member.groupId != null &&
                                member.groupId!.isNotEmpty) {
                              sub =
                                  _classSubmissions['${a.id}_group_${member.groupId}'];
                            }
                          } else {
                            sub = _classSubmissions['${a.id}_${member.uid}'];
                          }
                          if (sub != null && sub.score != null) {
                            summaryChips.add(
                              _buildMiniSummaryChip(
                                a.title.length > 8
                                    ? '${a.title.substring(0, 8)}..'
                                    : a.title,
                                sub.score!,
                                AppTheme.primary,
                              ),
                            );
                          }
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.assignment_turned_in_outlined,
                                  size: 14,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.classQuizProgress(
                                    doneCount,
                                    totalModules,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                              ],
                            ),
                            if (summaryChips.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: summaryChips,
                              ),
                            ] else if (totalModules > 0) ...[
                              const SizedBox(height: 4),
                              Text(
                                l10n.classQuizNoneDone,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.warning,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        }),
        ],
      ),
    );
  }

  Widget _buildAssignmentStatusChip({
    required Assignment assignment,
    required ClassMember student,
  }) {
    AssignmentSubmission? sub;
    if (assignment.isGroupAssignment) {
      if (student.groupId == null || student.groupId!.isEmpty) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: context.borderColor),
          ),
          child: const Text(
            'Belum ada kelompok',
            style: TextStyle(fontSize: 11, color: Colors.grey),
          ),
        );
      }
      sub = _classSubmissions['${assignment.id}_group_${student.groupId}'];
    } else {
      sub = _classSubmissions['${assignment.id}_${student.uid}'];
    }

    if (sub == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: context.borderColor),
        ),
        child: const Text(
          'Belum Mengerjakan (-)',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    if (sub.status == SubmissionStatus.graded) {
      final isLate =
          (sub.submittedAt != null &&
          sub.submittedAt!.isAfter(assignment.deadline));
      final label = isLate
          ? 'DINILAI (TERLAMBAT): ${sub.score!.toStringAsFixed(0)}'
          : 'DINILAI: ${sub.score!.toStringAsFixed(0)}';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.success.withAlpha(20),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isLate ? AppTheme.warning : AppTheme.success.withAlpha(50),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isLate ? AppTheme.warning : AppTheme.success,
          ),
        ),
      );
    }

    if (sub.status == SubmissionStatus.late) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.warning.withAlpha(20),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.warning.withAlpha(50)),
        ),
        child: const Text(
          'TERLAMBAT (Menunggu Nilai)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: AppTheme.warning,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.primary.withAlpha(20),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.primary.withAlpha(50)),
      ),
      child: const Text(
        'DIKUMPULKAN (Menunggu Nilai)',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: AppTheme.primary,
        ),
      ),
    );
  }

  Widget _buildMiniSummaryChip(String label, double score, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Text(
        '$label: ${score.toStringAsFixed(1)}',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.solidContentColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: context.borderColor, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(fontSize: 10, color: context.textSecondaryColor),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreChip({
    required String label,
    required bool hasModule,
    required double? score,
    required Color accentColor,
  }) {
    final l10n = AppLocalizations.of(context);
    if (!hasModule) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '$label: -',
          style: TextStyle(fontSize: 10, color: context.textSecondaryColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    final isDone = score != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: isDone
            ? accentColor.withAlpha(20)
            : AppTheme.warning.withAlpha(20),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDone
              ? accentColor.withAlpha(50)
              : AppTheme.warning.withAlpha(50),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isDone
                ? Icons.check_circle_outline_rounded
                : Icons.pending_outlined,
            size: 12,
            color: isDone ? accentColor : AppTheme.warning,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              isDone
                  ? '$label: ${score.toStringAsFixed(1)}'
                  : '$label: ${l10n.classScoreNotAvailable}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isDone ? accentColor : AppTheme.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentPersonalGradebook() {
    final l10n = AppLocalizations.of(context);
    if (_meetings.isEmpty) {
      return Center(
        child: Text(
          l10n.classNoMeetings,
          style: TextStyle(color: context.textSecondaryColor),
        ),
      );
    }

    final isDesktop = ResponsiveContainer.isDesktop(context);
    final purpleAccent = context.primaryAccent;

    return WebSmoothScroll(
      controller: _gradebookScrollController,
      child: ListView(
        controller: kIsWeb && isDesktop ? _gradebookScrollController : null,
        padding: isDesktop
            ? const EdgeInsets.fromLTRB(28, 12, 28, 32)
            : const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.tintedSurfaceColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: context.borderColor),
            ),
          child: Row(
            children: [
              Icon(
                Icons.school_outlined,
                size: 24,
                color: context.primaryAccent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.classStudentProgressTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: context.primaryAccent,
                      ),
                    ),
                    Text(
                      l10n.classStudentProgressBody(_classroom?.name ?? ''),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ..._meetings.map((meeting) {
          final preScore = meeting.pretestId != null
              ? _studentPersonalScores['pre_${meeting.pretestId}']
              : null;
          final postScore = meeting.posttestId != null
              ? _studentPersonalScores['post_${meeting.posttestId}']
              : null;

          return Card(
            color: context.solidContentColor,
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                isDesktop ? AppTheme.radiusLg : AppTheme.radiusMd,
              ),
              side: BorderSide(color: context.borderColor, width: 1.1),
            ),
            child: Padding(
              padding: EdgeInsets.all(isDesktop ? 16 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.classMeetingNumberTitle(meeting.number, meeting.title),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildScoreChip(
                          label: l10n.meetingModulePretest,
                          hasModule: meeting.pretestId != null,
                          score: preScore,
                          accentColor: context.secondaryAccent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildScoreChip(
                          label: l10n.meetingModulePosttest,
                          hasModule: meeting.posttestId != null,
                          score: postScore,
                          accentColor: purpleAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        ],
      ),
    );
  }

  Widget _buildMembersTab(bool isOwner, bool isStaff) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);

    final segmented = SegmentedButton<int>(
      segments: [
        ButtonSegment<int>(
          value: 0,
          label: Text(l10n.classMemberCount(_members.length)),
          icon: const Icon(Icons.person_rounded, size: 16),
        ),
        ButtonSegment<int>(
          value: 1,
          label: Text('${_groups.length} ${l10n.tabGroups}'),
          icon: const Icon(Icons.groups_rounded, size: 16),
        ),
      ],
      selected: {_memberSubTab},
      onSelectionChanged: (set) {
        setState(() => _memberSubTab = set.first);
      },
    );

    return Column(
      children: [
        Padding(
          padding: isDesktop
              ? const EdgeInsets.fromLTRB(28, 16, 28, 6)
              : const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: isDesktop
              ? Align(alignment: Alignment.centerLeft, child: segmented)
              : Row(children: [Expanded(child: segmented)]),
        ),
        Expanded(
          child: _memberSubTab == 1
              ? _buildGroupsTab(isOwner, isStaff)
              : _buildMembersList(isOwner, isStaff),
        ),
      ],
    );
  }

  Widget _buildMembersList(bool isOwner, bool isStaff) {
    final l10n = AppLocalizations.of(context);
    if (_members.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            l10n.classNoMembers,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    final query = _memberSearchQuery.trim().toLowerCase();
    final filteredMembers =
        _members.where((member) {
          if (query.isEmpty) return true;
          final matchName = member.displayName.toLowerCase().contains(query);
          final matchNim =
              member.nim != null && member.nim!.toLowerCase().contains(query);
          return matchName || matchNim;
        }).toList()..sort((a, b) {
          if (a.status == MemberStatus.pending &&
              b.status != MemberStatus.pending) {
            return -1;
          }
          if (a.status != MemberStatus.pending &&
              b.status == MemberStatus.pending) {
            return 1;
          }
          return a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          );
        });

    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;
    final accent = context.primaryAccent;
    final successAccent = context.successAccent;
    final errorAccent = context.errorAccent;

    return Column(
      children: [
        Padding(
          padding: isDesktop
              ? const EdgeInsets.fromLTRB(28, 10, 28, 12)
              : const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _memberSearchController,
            decoration: InputDecoration(
              hintText: 'Cari anggota berdasarkan nama atau NIM...',
              hintStyle: TextStyle(
                fontSize: 13,
                color: context.textSecondaryColor,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _memberSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _memberSearchController.clear();
                        setState(() => _memberSearchQuery = '');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: context.borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: context.borderColor),
              ),
            ),
            onChanged: (val) {
              setState(() => _memberSearchQuery = val);
            },
          ),
        ),
        Expanded(
          child: filteredMembers.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'Tidak ada anggota yang cocok dengan pencarian "$_memberSearchQuery".',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : isDesktop
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.solidContentColor,
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                      border: Border.all(
                        color:
                            context.strongBorderColor.withValues(alpha: 0.40),
                        width: 1.2,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: WebSmoothScroll(
                      controller: _membersScrollController,
                      child: ListView.separated(
                        controller: kIsWeb ? _membersScrollController : null,
                        // ignore: deprecated_member_use
                        cacheExtent: 500,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: filteredMembers.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: context.borderColor),
                      itemBuilder: (context, index) {
                        final member = filteredMembers[index];
                        final String identityPrefix;
                        if (member.accountType == AccountType.dosen) {
                          identityPrefix = 'NIP';
                        } else if (member.accountType ==
                            AccountType.mahasiswa) {
                          identityPrefix = 'NIM';
                        } else {
                          identityPrefix = '';
                        }

                        final showIdentity =
                            isStaff &&
                            identityPrefix.isNotEmpty &&
                            member.nim != null &&
                            member.nim!.trim().isNotEmpty;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: accent.withAlpha(isDark ? 34 : 20),
                            child: Text(
                              member.displayName.isNotEmpty
                                  ? member.displayName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            member.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: isStaff
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.classMemberTypeStatus(
                                        member.accountType.name,
                                        member.status.value,
                                      ),
                                    ),
                                    if (showIdentity)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          '$identityPrefix: ${member.nim}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                  ],
                                )
                              : null,
                          trailing: isStaff
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildMemberStatusBadge(member.status),
                                    if (isOwner &&
                                        member.status ==
                                            MemberStatus.pending) ...[
                                      const SizedBox(width: 4),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: Icon(
                                          Icons.check_circle_rounded,
                                          color: successAccent,
                                          size: 24,
                                        ),
                                        tooltip: l10n.classMemberApprove,
                                        onPressed: () =>
                                            _handleUpdateMemberStatus(
                                              member,
                                              MemberStatus.active,
                                            ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: Icon(
                                          Icons.cancel_rounded,
                                          color: errorAccent,
                                          size: 24,
                                        ),
                                        tooltip: l10n.classMemberReject,
                                        onPressed: () =>
                                            _handleUpdateMemberStatus(
                                              member,
                                              MemberStatus.removed,
                                            ),
                                      ),
                                    ],
                                  ],
                                )
                              : null,
                        );
                        },
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  // ignore: deprecated_member_use
                  cacheExtent: 500,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  itemCount: filteredMembers.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final member = filteredMembers[index];
                    final String identityPrefix;
                    if (member.accountType == AccountType.dosen) {
                      identityPrefix = 'NIP';
                    } else if (member.accountType == AccountType.mahasiswa) {
                      identityPrefix = 'NIM';
                    } else {
                      identityPrefix = '';
                    }

                    final showIdentity =
                        isStaff &&
                        identityPrefix.isNotEmpty &&
                        member.nim != null &&
                        member.nim!.trim().isNotEmpty;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: accent.withAlpha(isDark ? 34 : 20),
                        child: Text(
                          member.displayName.isNotEmpty
                              ? member.displayName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        member.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: isStaff
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.classMemberTypeStatus(
                                    member.accountType.name,
                                    member.status.value,
                                  ),
                                ),
                                if (showIdentity)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '$identityPrefix: ${member.nim}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : null,
                      trailing: isStaff
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildMemberStatusBadge(member.status),
                                if (isOwner &&
                                    member.status == MemberStatus.pending) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    icon: Icon(
                                      Icons.check_circle_rounded,
                                      color: successAccent,
                                      size: 24,
                                    ),
                                    tooltip: l10n.classMemberApprove,
                                    onPressed: () => _handleUpdateMemberStatus(
                                      member,
                                      MemberStatus.active,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    icon: Icon(
                                      Icons.cancel_rounded,
                                      color: errorAccent,
                                      size: 24,
                                    ),
                                    tooltip: l10n.classMemberReject,
                                    onPressed: () => _handleUpdateMemberStatus(
                                      member,
                                      MemberStatus.removed,
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _handleUpdateMemberStatus(
    ClassMember member,
    MemberStatus newStatus,
  ) async {
    final l10n = AppLocalizations.of(context);
    final isApprove = newStatus == MemberStatus.active;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isApprove
              ? l10n.classMemberApproveConfirmTitle
              : l10n.classMemberRejectConfirmTitle,
        ),
        content: Text(
          isApprove
              ? l10n.classMemberApproveConfirmDesc(member.displayName)
              : l10n.classMemberRejectConfirmDesc(member.displayName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: isApprove
                ? ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.success,
                    foregroundColor: Colors.white,
                  )
                : ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.error,
                    foregroundColor: Colors.white,
                  ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              isApprove ? l10n.classMemberApprove : l10n.classMemberReject,
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _classRepository.updateMemberStatus(
        classId: widget.classId,
        memberUid: member.uid,
        status: newStatus,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isApprove
                  ? l10n.classMemberApproveSuccess
                  : l10n.classMemberRejectSuccess,
            ),
            backgroundColor: isApprove ? AppTheme.success : AppTheme.error,
          ),
        );
        _loadAllData(isSoftRefresh: true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui status anggota: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Widget _buildModuleIcon(IconData icon, bool active) {
    return Icon(
      icon,
      size: 16,
      color: active
          ? context.primaryAccent
          : context.textSecondaryColor.withAlpha(context.isDarkMode ? 100 : 80),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isDark = context.isDarkMode;
    final isArchived = status.toLowerCase() == 'archived';
    final isPublished =
        status.toLowerCase() == 'published' || status.toLowerCase() == 'active';
    final color = isPublished
        ? context.successAccent
        : (isArchived ? context.textSecondaryColor : context.warningAccent);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 34 : 25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(isDark ? 90 : 50)),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildMemberStatusBadge(MemberStatus status) {
    final isDark = context.isDarkMode;
    Color color;
    switch (status) {
      case MemberStatus.active:
        color = context.successAccent;
        break;
      case MemberStatus.pending:
        color = context.warningAccent;
        break;
      case MemberStatus.removed:
        color = context.errorAccent;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 34 : 25),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.value.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // ============================================================================
  // TAB KELOMPOK (FITUR E)
  // ============================================================================

  Widget _buildGroupsTab(bool isOwner, bool isStaff) {
    final l10n = AppLocalizations.of(context);

    if (_groups.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.groups_outlined,
                size: 56,
                color: context.textSecondaryColor.withAlpha(128),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.groupsEmptyTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.groupsEmptyDesc,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.textSecondaryColor),
              ),
              if (isOwner) ...[
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _showCreateGroupDialog,
                  icon: const Icon(Icons.group_add_rounded),
                  label: Text(l10n.groupsCreateBtn),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final isDesktop = ResponsiveContainer.isDesktop(context);

    if (isDesktop) {
      final rowCount = (_groups.length / 2).ceil();
      return RefreshIndicator(
        onRefresh: _loadAllData,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
          itemCount: rowCount,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, rowIndex) {
            final leftIndex = rowIndex * 2;
            final rightIndex = leftIndex + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildGroupCard(_groups[leftIndex], isOwner)),
                const SizedBox(width: 16),
                Expanded(
                  child: rightIndex < _groups.length
                      ? _buildGroupCard(_groups[rightIndex], isOwner)
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAllData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (isOwner)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Text(
                    '${_groups.length} ${l10n.tabGroups}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: context.textSecondaryColor),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _showCreateGroupDialog,
                    icon: const Icon(Icons.group_add_rounded, size: 18),
                    label: Text(l10n.groupsCreateBtn),
                    style: ElevatedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ..._groups.map((group) => _buildGroupCard(group, isOwner)),
        ],
      ),
    );
  }

  Widget _buildGroupCard(ClassGroup group, bool isOwner) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;
    final accent = context.primaryAccent;
    final warningAccent = context.warningAccent;
    final errorAccent = context.errorAccent;

    return Card(
      margin: isDesktop ? EdgeInsets.zero : const EdgeInsets.only(bottom: 12),
      elevation: isDesktop ? 0 : 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isDesktop ? 16 : 14),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(isDark ? 34 : 20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.groups_rounded, color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.groupsMemberCount(group.memberUids.length),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOwner) ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: l10n.meetingEditAction,
                    onPressed: () => _showEditGroupDialog(group),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: errorAccent,
                      size: 20,
                    ),
                    tooltip: l10n.meetingDeleteAction,
                    onPressed: () => _confirmDeleteGroup(group),
                  ),
                ],
              ],
            ),
            if (group.memberUids.isNotEmpty) ...[
              const Divider(height: 20),
              ...group.memberUids.map((uid) {
                final name = group.memberNames[uid] ?? 'Mahasiswa';
                final isLeader = uid == group.leaderUid;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: isLeader
                            ? warningAccent.withAlpha(isDark ? 36 : 30)
                            : context.borderColor,
                        child: Icon(
                          isLeader ? Icons.star_rounded : Icons.person_rounded,
                          size: 14,
                          color: isLeader
                              ? warningAccent
                              : context.textSecondaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isLeader
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (isLeader)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: warningAccent.withAlpha(isDark ? 34 : 20),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            l10n.groupsLeaderLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: warningAccent,
                            ),
                          ),
                        ),
                      if (isOwner && !isLeader)
                        PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 16,
                            color: context.textSecondaryColor,
                          ),
                          onSelected: (val) {
                            if (val == 'leader') {
                              _setGroupLeader(group, uid);
                            }
                          },
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'leader',
                              child: Text(
                                l10n.groupsSetLeader,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateGroupDialog() async {
    final l10n = AppLocalizations.of(context);
    List<ClassMember> availableMembers = [];
    try {
      availableMembers = await _groupRepository.getAvailableMembers(
        widget.classId,
      );
    } catch (_) {
      availableMembers = [];
    }
    if (!mounted) return;

    final result = await showDialog<GroupDialogResult>(
      context: context,
      builder: (ctx) => GroupFormDialog(
        pool: availableMembers,
        initialSelected: const {},
        isEdit: false,
        existingGroupCount: _groups.length,
        classId: widget.classId,
      ),
    );

    if (result != null && mounted) {
      try {
        if (result.isRandom && result.randomGroups != null) {
          await _groupRepository.createRandomizedGroups(
            classId: widget.classId,
            groups: result.randomGroups!,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${result.randomGroups!.length} kelompok berhasil dibentuk secara acak.',
                ),
                backgroundColor: AppTheme.success,
              ),
            );
            _loadAllData(isSoftRefresh: true);
          }
        } else if (result.manualGroup != null) {
          final formData = result.manualGroup!;
          await _groupRepository.createGroup(
            classId: widget.classId,
            name: formData.name,
            members: formData.selectedMembers,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(l10n.groupsCreateSuccess),
                backgroundColor: AppTheme.success,
              ),
            );
            _loadAllData(isSoftRefresh: true);
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditGroupDialog(ClassGroup group) async {
    final l10n = AppLocalizations.of(context);
    final currentMembers = _members
        .where((m) => group.memberUids.contains(m.uid))
        .toList();
    List<ClassMember> pool = [];

    try {
      final available = await _groupRepository.getAvailableMembers(
        widget.classId,
      );
      final currentUids = currentMembers.map((m) => m.uid).toSet();
      final extraAvailable = available
          .where((m) => !currentUids.contains(m.uid))
          .toList();
      pool = [...currentMembers, ...extraAvailable];
    } catch (_) {
      pool = List.from(currentMembers);
    }
    if (!mounted) return;

    final result = await showDialog<GroupDialogResult>(
      context: context,
      builder: (ctx) => GroupFormDialog(
        initialName: group.name,
        pool: pool,
        initialSelected: currentMembers.toSet(),
        isEdit: true,
        classId: widget.classId,
      ),
    );

    if (result != null && result.manualGroup != null && mounted) {
      final formData = result.manualGroup!;
      try {
        final initialUids = group.memberUids.toSet();
        final currentSelectedUids = formData.selectedMembers
            .map((m) => m.uid)
            .toSet();

        final newMembers = formData.selectedMembers
            .where((m) => !initialUids.contains(m.uid))
            .toList();
        final removedUids = initialUids
            .where((uid) => !currentSelectedUids.contains(uid))
            .toList();

        String? newLeader = group.leaderUid;
        if (newLeader != null && !currentSelectedUids.contains(newLeader)) {
          newLeader = formData.selectedMembers.isNotEmpty
              ? formData.selectedMembers.first.uid
              : null;
        }

        await _groupRepository.updateGroup(
          classId: widget.classId,
          groupId: group.id,
          name: formData.name,
          leaderUid: newLeader,
          newMembers: newMembers,
          removedMemberUids: removedUids,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.groupsEditSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
          _loadAllData(isSoftRefresh: true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteGroup(ClassGroup group) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.groupsDeleteConfirmTitle),
        content: Text(l10n.groupsDeleteConfirmDesc(group.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.meetingDeleteAction),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _groupRepository.deleteGroup(
          classId: widget.classId,
          groupId: group.id,
          memberUids: group.memberUids,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.groupsDeleteSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
          _loadAllData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _setGroupLeader(ClassGroup group, String leaderUid) async {
    try {
      await _groupRepository.updateGroup(
        classId: widget.classId,
        groupId: group.id,
        name: group.name,
        leaderUid: leaderUid,
        newMembers: [],
        removedMemberUids: [],
      );
      _loadAllData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  _SliverTabBarDelegate(this.tabBar, {required this.backgroundColor});

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: backgroundColor, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) {
    return oldDelegate.tabBar != tabBar ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}
