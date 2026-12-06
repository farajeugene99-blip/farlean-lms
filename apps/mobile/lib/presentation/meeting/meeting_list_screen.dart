import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/auth/role_guard.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/content_status.dart';
import '../../models/meeting.dart';
import '../../repositories/meeting_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/class_provider.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/responsive_container.dart';
import '../widgets/web_smooth_scroll.dart';
import 'create_meeting_dialog.dart';
import 'meeting_status_localization.dart';

class MeetingListScreen extends StatefulWidget {
  final String? classId;
  final MeetingRepository? meetingRepository;

  const MeetingListScreen({super.key, this.classId, this.meetingRepository});

  @override
  State<MeetingListScreen> createState() => _MeetingListScreenState();
}

class _MeetingListScreenState extends State<MeetingListScreen>
    with AutomaticKeepAliveClientMixin {
  late final MeetingRepository _meetingRepository;
  final WebSmoothScrollController _webScrollController =
      WebSmoothScrollController();
  List<Meeting> _meetings = [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _currentClassId;
  bool _entered = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _webScrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _meetingRepository = widget.meetingRepository ?? MeetingRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _entered = true);
      }
    });
    _loadMeetings();
  }

  @override
  void didUpdateWidget(covariant MeetingListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classId != widget.classId) {
      _loadMeetings();
    }
  }

  String _getEffectiveClassId() {
    final classProvider = context.read<ClassProvider>();
    final fromWidget = widget.classId?.trim() ?? '';
    if (fromWidget.isNotEmpty && fromWidget != 'default_class') {
      return fromWidget;
    }
    return classProvider.selectedClassId ??
        (classProvider.hasSingleClass ? classProvider.singleClassId ?? '' : '');
  }

  bool _hasActiveAuth(AuthProvider authProvider) {
    if (!authProvider.isAuthenticated || authProvider.isSigningOut) {
      return false;
    }
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
      return false;
    }
    return true;
  }

  Future<void> _loadMeetings({
    String? targetClassId,
    bool isSoftRefresh = false,
  }) async {
    final authProvider = context.read<AuthProvider>();
    if (!_hasActiveAuth(authProvider)) {
      if (mounted) {
        setState(() {
          _meetings = [];
          _isLoading = false;
          _errorMessage = null;
          _currentClassId = null;
        });
      }
      return;
    }

    final effectiveClassId = targetClassId ?? _getEffectiveClassId();

    if (effectiveClassId.isEmpty || effectiveClassId == 'default_class') {
      if (mounted) {
        setState(() {
          _meetings = [];
          _isLoading = false;
          _errorMessage = null;
        });
      }
      return;
    }

    if (!isSoftRefresh || _meetings.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final isStaff = RoleGuard.isStaff(authProvider.appUser);

    try {
      final list = await _meetingRepository.getMeetingsByClass(
        effectiveClassId,
        isStaff: isStaff,
      );
      if (mounted) {
        setState(() {
          _meetings = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        String friendlyMessage;
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('permission-denied') ||
            errorString.contains('evaluation error')) {
          friendlyMessage = isStaff
              ? l10n.meetingErrorPermissionStaff
              : l10n.meetingErrorPermissionStudent;
        } else if (errorString.contains('network') ||
            errorString.contains('unavailable')) {
          friendlyMessage = l10n.meetingErrorNetwork;
        } else {
          friendlyMessage = l10n.meetingErrorLoadFailed(e.toString());
        }

        setState(() {
          _errorMessage = friendlyMessage;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showCreateMeetingDialog() async {
    final l10n = AppLocalizations.of(context);
    final outerMessenger = ScaffoldMessenger.of(context);
    final effectiveClassId = _getEffectiveClassId();
    if (effectiveClassId.isEmpty || effectiveClassId == 'default_class') {
      outerMessenger.showSnackBar(
        SnackBar(
          content: Text(l10n.meetingSelectClassFirst),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final formData = await showDialog<MeetingFormData>(
      context: context,
      builder: (ctx) => CreateMeetingDialog(
        initialNumber: _meetings.length + 1,
        submitButtonText: l10n.meetingSaveDraftBtn,
      ),
    );

    if (formData != null && mounted) {
      try {
        final meeting = Meeting(
          id: '',
          classId: effectiveClassId,
          number: formData.number,
          title: formData.title,
          date: DateTime.now(),
          status: ContentStatus.draft,
        );
        await _meetingRepository.createMeeting(meeting);
        if (mounted) {
          _loadMeetings(isSoftRefresh: true);
        }
      } catch (e) {
        outerMessenger.showSnackBar(
          SnackBar(
            content: Text(l10n.meetingCreateFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  bool _isSyncingSchedule = false;

  Future<void> _syncScheduledMeetings() async {
    if (_isSyncingSchedule) return;
    setState(() => _isSyncingSchedule = true);
    final l10n = AppLocalizations.of(context);
    try {
      final promoted = await _meetingRepository.syncScheduledMeetings(
        classId: _getEffectiveClassId().isEmpty ? null : _getEffectiveClassId(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingSyncScheduleSuccess(promoted)),
            backgroundColor: AppTheme.success,
          ),
        );
        _loadMeetings();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingSyncFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncingSchedule = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    if (!_hasActiveAuth(authProvider)) {
      return const SizedBox.shrink();
    }
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isDesktop = ResponsiveContainer.isDesktop(context);

    return Scaffold(
      backgroundColor: isDesktop ? Colors.transparent : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(l10n.meetingListTitle),
              actions: [
                if (isStaff)
                  IconButton(
                    icon: _isSyncingSchedule
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded),
                    tooltip: l10n.meetingSyncTooltip,
                    onPressed: _isSyncingSchedule
                        ? null
                        : _syncScheduledMeetings,
                  ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: l10n.meetingRefreshTooltip,
                  onPressed: _loadMeetings,
                ),
                const SizedBox(width: 8),
              ],
            ),
      floatingActionButton: (!isDesktop && isStaff)
          ? FloatingActionButton.extended(
              onPressed: _showCreateMeetingDialog,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.meetingAddFab),
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: ResponsiveContainer.content(child: _buildBody(isStaff)),
    );
  }

  Widget _buildBody(bool isStaff) {
    final l10n = AppLocalizations.of(context);
    final classProvider = context.watch<ClassProvider>();
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final effectiveClassId = _getEffectiveClassId();
    if (effectiveClassId.isEmpty || effectiveClassId == 'default_class') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.class_outlined,
                size: 56,
                color: AppTheme.textSecondary.withAlpha(128),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.meetingNoClassTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.meetingNoClassBody,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => context.push(AppConstants.joinClassRoute),
                icon: const Icon(Icons.key_rounded),
                label: Text(l10n.meetingJoinClassBtn),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentClassId != null && _currentClassId != effectiveClassId) {
      _currentClassId = effectiveClassId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadMeetings();
      });
    } else {
      _currentClassId = effectiveClassId;
    }

    final activeFilter = classProvider.activeModuleFilter;
    final filteredMeetings = _meetings.where((m) {
      switch (activeFilter) {
        case 'pretest':
          return m.pretestId != null && m.pretestId!.isNotEmpty;
        case 'materi':
          return m.materiId != null && m.materiId!.isNotEmpty;
        case 'video':
          return m.videoId != null && m.videoId!.isNotEmpty;
        case 'assignment':
        case 'tugas':
          return m.assignmentId != null && m.assignmentId!.isNotEmpty;
        case 'posttest':
          return m.posttestId != null && m.posttestId!.isNotEmpty;
        default:
          return true;
      }
    }).toList();

    String filterLabel(String filter) {
      switch (filter) {
        case 'pretest':
          return 'Pretest';
        case 'materi':
          return 'Materi';
        case 'video':
          return 'Video';
        case 'assignment':
        case 'tugas':
          return 'Tugas';
        case 'posttest':
          return 'Posttest';
        default:
          return filter;
      }
    }

    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final entryDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 420);

    final contentColumn = Column(
      children: [
        if (isDesktop)
          _buildDesktopWorkspaceHeader(
            context,
            l10n,
            isStaff: isStaff,
            classProvider: classProvider,
            effectiveClassId: effectiveClassId,
          )
        else if (classProvider.allClasses.isNotEmpty) ...[
          _buildClassSelectorBar(
            classProvider,
            effectiveClassId,
            isDesktop: false,
          ),
          _buildModuleFilterBar(classProvider, isDesktop: false),
        ],
        Expanded(
          child: _isLoading
              ? LoadingIndicator(message: l10n.meetingLoading)
              : _errorMessage != null
              ? ErrorView(message: _errorMessage!, onRetry: _loadMeetings)
              : _meetings.isEmpty
              ? _buildEmptyMeetingsView(isStaff)
              : filteredMeetings.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list_off_rounded,
                          size: 48,
                          color: context.textSecondaryColor.withAlpha(128),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tidak ada pertemuan dengan modul ${filterLabel(activeFilter)}',
                          style: TextStyle(
                            color: context.textSecondaryColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () =>
                              classProvider.setActiveModuleFilter('all'),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Tampilkan Semua'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMeetings,
                  child: isDesktop
                      ? WebSmoothScroll(
                          controller: _webScrollController,
                          child: ListView.separated(
                            controller: kIsWeb && isDesktop
                                ? _webScrollController
                                : null,
                            padding: const EdgeInsets.fromLTRB(28, 16, 28, 40),
                            itemCount: (filteredMeetings.length / 2).ceil(),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, rowIndex) {
                              final leftIndex = rowIndex * 2;
                              final rightIndex = leftIndex + 1;
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _buildMeetingCard(
                                      filteredMeetings[leftIndex],
                                      isStaff,
                                      isDesktop: true,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: rightIndex < filteredMeetings.length
                                        ? _buildMeetingCard(
                                            filteredMeetings[rightIndex],
                                            isStaff,
                                            isDesktop: true,
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              );
                            },
                          ),
                        )
                      : WebSmoothScroll(
                          controller: _webScrollController,
                          child: ListView.separated(
                            controller: kIsWeb && isDesktop
                                ? _webScrollController
                                : null,
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                            itemCount: filteredMeetings.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final meeting = filteredMeetings[index];
                              return _buildMeetingCard(meeting, isStaff);
                            },
                          ),
                        ),
                ),
        ),
      ],
    );

    if (!isDesktop) return contentColumn;

    return AnimatedOpacity(
      opacity: _entered || disableAnimations ? 1.0 : 0.0,
      duration: entryDuration,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _entered || disableAnimations
            ? Offset.zero
            : const Offset(0, 0.02),
        duration: entryDuration,
        curve: Curves.easeOutCubic,
        child: contentColumn,
      ),
    );
  }

  Widget _buildDesktopWorkspaceHeader(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isStaff,
    required ClassProvider classProvider,
    required String effectiveClassId,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.meetingListTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: context.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kelola dan akses pertemuan, modul materi, serta evaluasi kelas.',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (isStaff)
                    AppLiquidGlassButton(
                      onPressed: _isSyncingSchedule
                          ? null
                          : _syncScheduledMeetings,
                      icon: Icons.sync_rounded,
                      label: l10n.meetingSyncTooltip,
                      isPrimary: false,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: l10n.meetingRefreshTooltip,
                    onPressed: _loadMeetings,
                  ),
                  if (isStaff)
                    AppLiquidGlassButton(
                      onPressed: _showCreateMeetingDialog,
                      icon: Icons.add_rounded,
                      label: l10n.meetingAddFab,
                      isPrimary: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (classProvider.allClasses.isNotEmpty) ...[
            const SizedBox(height: 16),
            AppLiquidGlassPanel(
              borderRadius: AppTheme.radiusGlass,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.school_outlined,
                    size: 18,
                    color: context.primaryAccent,
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        isDense: true,
                        value:
                            classProvider.allClasses.any(
                              (c) => c.id == effectiveClassId,
                            )
                            ? effectiveClassId
                            : classProvider.allClasses.first.id,
                        items: classProvider.allClasses.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(
                              c.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (newId) {
                          if (newId != null && newId != effectiveClassId) {
                            classProvider.selectClass(newId);
                            context.go(
                              '${AppConstants.materiRoute}?classId=$newId',
                            );
                            _loadMeetings(targetClassId: newId);
                          }
                        },
                      ),
                    ),
                  ),
                  Container(
                    height: 24,
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    color: context.borderColor,
                  ),
                  Expanded(
                    child: _buildModuleFilterBar(
                      classProvider,
                      isDesktop: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModuleFilterBar(
    ClassProvider classProvider, {
    bool isDesktop = false,
  }) {
    final activeFilter = classProvider.activeModuleFilter;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 24 : 16,
        vertical: isDesktop ? 10 : 6,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          children: [
            ChoiceChip(
              label: const Text('Semua'),
              selected: activeFilter == 'all',
              onSelected: (_) => classProvider.setActiveModuleFilter('all'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Pretest'),
              selected: activeFilter == 'pretest',
              onSelected: (_) => classProvider.setActiveModuleFilter('pretest'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Materi'),
              selected: activeFilter == 'materi',
              onSelected: (_) => classProvider.setActiveModuleFilter('materi'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Video'),
              selected: activeFilter == 'video',
              onSelected: (_) => classProvider.setActiveModuleFilter('video'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Tugas'),
              selected: activeFilter == 'assignment' || activeFilter == 'tugas',
              onSelected: (_) =>
                  classProvider.setActiveModuleFilter('assignment'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Posttest'),
              selected: activeFilter == 'posttest',
              onSelected: (_) =>
                  classProvider.setActiveModuleFilter('posttest'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassSelectorBar(
    ClassProvider classProvider,
    String effectiveClassId, {
    bool isDesktop = false,
  }) {
    if (classProvider.allClasses.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        isExpanded: true,
        value: classProvider.allClasses.any((c) => c.id == effectiveClassId)
            ? effectiveClassId
            : classProvider.allClasses.first.id,
        items: classProvider.allClasses.map((c) {
          return DropdownMenuItem<String>(
            value: c.id,
            child: Text(
              c.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          );
        }).toList(),
        onChanged: (newId) {
          if (newId != null && newId != effectiveClassId) {
            classProvider.selectClass(newId);
            context.go('${AppConstants.materiRoute}?classId=$newId');
            _loadMeetings(targetClassId: newId);
          }
        },
      ),
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 24 : 16,
        vertical: isDesktop ? 10 : 8,
      ),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(
          bottom: BorderSide(color: context.borderColor.withAlpha(100)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.school_outlined, size: 20, color: context.primaryColor),
          const SizedBox(width: 8),
          Text(
            l10n.meetingClassLabel,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(width: 8),
          if (isDesktop)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: dropdown,
            )
          else
            Expanded(child: dropdown),
        ],
      ),
    );
  }

  Widget _buildEmptyMeetingsView(bool isStaff) {
    final l10n = AppLocalizations.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 56,
              color: AppTheme.textSecondary.withAlpha(128),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.meetingEmptyTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              isStaff
                  ? l10n.meetingEmptyStaffDesc
                  : l10n.meetingEmptyStudentDesc,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (isStaff) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _showCreateMeetingDialog,
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.meetingCreateFirstBtn),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMeetingCard(
    Meeting meeting,
    bool isStaff, {
    bool isDesktop = false,
  }) {
    final l10n = AppLocalizations.of(context);

    final innerContent = InkWell(
      onTap: () async {
        await context.push('/meetings/${meeting.id}', extra: meeting);
        _loadMeetings();
      },
      borderRadius: BorderRadius.circular(isDesktop ? 18 : 16),
      child: Padding(
        padding: EdgeInsets.all(isDesktop ? 18.0 : 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    l10n.meetingCardNumber(meeting.number),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                if (isStaff || meeting.status == ContentStatus.scheduled)
                  _buildStatusBadge(meeting.status, l10n),
              ],
            ),
            const SizedBox(height: 10),
            Text(meeting.title, style: Theme.of(context).textTheme.titleMedium),
            if (meeting.status == ContentStatus.scheduled &&
                meeting.publishAt != null) ...[
              const SizedBox(height: 4),
              () {
                final schedColor = context.isDarkMode
                    ? const Color(0xFF60A5FA)
                    : Colors.blue;
                return Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 14, color: schedColor),
                    const SizedBox(width: 4),
                    Text(
                      l10n.meetingPublishAtLabel(
                        DateFormatter.formatWib(meeting.publishAt),
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        color: schedColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              }(),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _buildModuleChip(
                  Icons.quiz_outlined,
                  l10n.meetingModulePretest,
                  meeting.pretestId != null,
                ),
                _buildModuleChip(
                  Icons.menu_book_rounded,
                  l10n.meetingModuleMateri,
                  meeting.materiId != null,
                ),
                _buildModuleChip(
                  Icons.play_circle_outline_rounded,
                  l10n.meetingModuleVideo,
                  meeting.videoId != null,
                ),
                _buildModuleChip(
                  Icons.assignment_turned_in_rounded,
                  l10n.meetingModulePosttest,
                  meeting.posttestId != null,
                ),
                _buildModuleChip(
                  Icons.task_alt_rounded,
                  l10n.meetingModuleAssignment,
                  meeting.assignmentId != null,
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return RepaintBoundary(
      child: isDesktop
          ? _DesktopHoverMeetingCard(child: innerContent)
          : Card(child: innerContent),
    );
  }

  Widget _buildStatusBadge(ContentStatus status, AppLocalizations l10n) {
    Color color;
    switch (status) {
      case ContentStatus.published:
        color = AppTheme.success;
        break;
      case ContentStatus.scheduled:
        color = context.isDarkMode ? const Color(0xFF60A5FA) : Colors.blue;
        break;
      case ContentStatus.archived:
        color = context.textSecondaryColor;
        break;
      case ContentStatus.draft:
        color = AppTheme.warning;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(50)),
      ),
      child: Text(
        MeetingStatusLocalization.label(status, l10n),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildModuleChip(IconData icon, String label, bool isAvailable) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isAvailable ? context.surfaceColor : context.backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isAvailable ? context.borderColor : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: isAvailable
                ? context.primaryColor
                : context.textSecondaryColor.withAlpha(100),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isAvailable
                  ? context.textPrimaryColor
                  : context.textSecondaryColor.withAlpha(128),
              fontWeight: isAvailable ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopHoverMeetingCard extends StatefulWidget {
  final Widget child;

  const _DesktopHoverMeetingCard({required this.child});

  @override
  State<_DesktopHoverMeetingCard> createState() =>
      _DesktopHoverMeetingCardState();
}

class _DesktopHoverMeetingCardState extends State<_DesktopHoverMeetingCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          _isHovered && !disableAnimations ? -3 : 0,
          0,
        ),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered
                ? context.primaryColor.withAlpha(130)
                : context.borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(
                context.isDarkMode
                    ? (_isHovered ? 60 : 35)
                    : (_isHovered ? 18 : 10),
              ),
              blurRadius: _isHovered ? 20 : 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: widget.child,
        ),
      ),
    );
  }
}
