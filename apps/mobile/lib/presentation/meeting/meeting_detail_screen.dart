import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/assignment.dart';
import '../../models/content_status.dart';
import '../../models/class_member.dart';
import '../../models/material_content.dart';
import '../../models/meeting.dart';
import '../../models/posttest.dart';
import '../../models/pretest.dart';
import '../../models/question.dart';
import '../../models/video_item.dart';
import '../../repositories/assignment_repository.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/class_repository.dart';
import '../../repositories/material_repository.dart';
import '../../repositories/meeting_repository.dart';
import '../../repositories/posttest_repository.dart';
import '../../repositories/pretest_repository.dart';
import '../../repositories/video_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/youtube_oembed_service.dart';
import '../../utils/question_bulk_parser.dart';
import '../ai/ai_tutor_screen.dart';
import '../class/create_assignment_dialog.dart';
import '../class/widgets/qr_attendance_dialog.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';
import '../widgets/web_smooth_scroll.dart';
import '../class/widgets/qr_scanner_dialog.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../material/widgets/material_type_bottom_sheet.dart';
import 'meeting_status_localization.dart';

class MeetingDetailScreen extends StatefulWidget {
  final String meetingId;
  final Meeting? initialMeeting;
  final MeetingRepository? meetingRepository;
  final MaterialRepository? materialRepository;
  final VideoRepository? videoRepository;
  final PretestRepository? pretestRepository;
  final PosttestRepository? posttestRepository;
  final AssignmentRepository? assignmentRepository;
  final AttendanceRepository? attendanceRepository;
  final ClassRepository? classRepository;

  const MeetingDetailScreen({
    super.key,
    required this.meetingId,
    this.initialMeeting,
    this.meetingRepository,
    this.materialRepository,
    this.videoRepository,
    this.pretestRepository,
    this.posttestRepository,
    this.assignmentRepository,
    this.attendanceRepository,
    this.classRepository,
  });

  @override
  State<MeetingDetailScreen> createState() => _MeetingDetailScreenState();
}

class _MeetingDetailScreenState extends State<MeetingDetailScreen> {
  late final MeetingRepository _meetingRepository;
  late final MaterialRepository _materialRepository;
  late final VideoRepository _videoRepository;
  late final PretestRepository _pretestRepository;
  late final PosttestRepository _posttestRepository;
  late final AssignmentRepository _assignmentRepository;
  late final AttendanceRepository _attendanceRepository;
  late final ClassRepository _classRepository;
  final WebSmoothScrollController _webScrollController =
      WebSmoothScrollController();

  Meeting? _meeting;
  Assignment? _linkedAssignment;
  MaterialContent? _linkedMaterial;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isSyncingSchedule = false;
  bool _isPendingMember = false;

  @override
  void initState() {
    super.initState();
    _meetingRepository = widget.meetingRepository ?? MeetingRepository();
    _materialRepository = widget.materialRepository ?? MaterialRepository();
    _videoRepository = widget.videoRepository ?? VideoRepository();
    _pretestRepository = widget.pretestRepository ?? PretestRepository();
    _posttestRepository = widget.posttestRepository ?? PosttestRepository();
    _assignmentRepository =
        widget.assignmentRepository ?? AssignmentRepository();
    _attendanceRepository =
        widget.attendanceRepository ?? AttendanceRepository();
    _classRepository = widget.classRepository ?? ClassRepository();

    _meeting = widget.initialMeeting;
    if (_meeting == null) {
      _loadMeetingDetail();
    } else {
      _isLoading = false;
      _loadLinkedAssignmentOnly();
      _loadLinkedMaterialOnly();
      _checkPendingMembership(_meeting!.classId);
    }
  }

  @override
  void dispose() {
    _webScrollController.dispose();
    super.dispose();
  }

  Future<void> _checkPendingMembership(String classId) async {
    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final uid = authProvider.firebaseUser?.uid ?? '';
    if (!isStaff && uid.isNotEmpty && classId.isNotEmpty) {
      try {
        final membership = await _classRepository.getMyMembership(classId, uid);
        if (membership != null && membership.status == MemberStatus.pending) {
          if (mounted) {
            setState(() {
              _isPendingMember = true;
              _isLoading = false;
            });
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _loadLinkedMaterialOnly() async {
    final meeting = _meeting;
    if (meeting == null ||
        meeting.materiId == null ||
        meeting.materiId!.isEmpty) {
      return;
    }
    try {
      final mat = await _materialRepository.getMaterial(meeting.materiId!);
      if (mounted && mat != null) {
        setState(() => _linkedMaterial = mat);
      }
    } catch (_) {}
  }

  Future<void> _loadLinkedAssignmentOnly() async {
    final meeting = _meeting;
    if (meeting == null) return;
    try {
      Assignment? linkedAssign;
      if (meeting.assignmentId != null && meeting.assignmentId!.isNotEmpty) {
        try {
          linkedAssign = await _assignmentRepository.getAssignment(
            meeting.classId,
            meeting.assignmentId!,
          );
        } catch (_) {}
      }
      if (linkedAssign == null) {
        try {
          linkedAssign = await _assignmentRepository.getAssignmentByMeeting(
            meeting.classId,
            meeting.id,
          );
        } catch (_) {}
      }
      if (mounted && linkedAssign != null) {
        setState(() {
          _linkedAssignment = linkedAssign;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadMeetingDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final doc = await _meetingRepository.getMeeting(widget.meetingId);
      Assignment? linkedAssign;
      MaterialContent? linkedMat;
      if (doc != null) {
        if (!mounted) return;
        final authProvider = context.read<AuthProvider>();
        final isStaff = RoleGuard.isStaff(authProvider.appUser);
        final uid = authProvider.firebaseUser?.uid ?? '';

        if (!isStaff && uid.isNotEmpty) {
          try {
            final membership = await _classRepository.getMyMembership(
              doc.classId,
              uid,
            );
            if (membership != null &&
                membership.status == MemberStatus.pending) {
              if (mounted) {
                setState(() {
                  _meeting = doc;
                  _isPendingMember = true;
                  _isLoading = false;
                });
              }
              return;
            }
          } catch (_) {}
        }

        if (doc.assignmentId != null && doc.assignmentId!.isNotEmpty) {
          try {
            linkedAssign = await _assignmentRepository.getAssignment(
              doc.classId,
              doc.assignmentId!,
            );
          } catch (_) {
            linkedAssign = null;
          }
        }
        if (linkedAssign == null) {
          try {
            linkedAssign = await _assignmentRepository.getAssignmentByMeeting(
              doc.classId,
              doc.id,
            );
          } catch (_) {
            linkedAssign = null;
          }
        }
        if (doc.materiId != null && doc.materiId!.isNotEmpty) {
          try {
            linkedMat = await _materialRepository.getMaterial(doc.materiId!);
          } catch (_) {
            linkedMat = null;
          }
        }
      }

      if (mounted) {
        setState(() {
          _meeting = doc;
          _linkedAssignment = linkedAssign;
          _linkedMaterial = linkedMat;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _errorMessage = l10n.meetingLoadDetailFailed(e.toString());
          _isLoading = false;
        });
      }
    }
  }

  bool get _isScheduledLockedForStudent {
    if (_meeting == null) return false;
    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    if (isStaff) return false;
    if (_meeting!.status == ContentStatus.scheduled) {
      if (_meeting!.publishAt != null &&
          DateTime.now().isBefore(_meeting!.publishAt!)) {
        return true;
      }
    }
    return false;
  }

  void _showScheduledLockNotice() {
    final l10n = AppLocalizations.of(context);
    final publishText = _meeting?.publishAt != null
        ? DateFormatter.formatWib(_meeting!.publishAt)
        : l10n.meetingScheduledFutureFallback;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.meetingScheduledLockedNotice(publishText)),
        backgroundColor: AppTheme.warning,
      ),
    );
  }

  Future<void> _showScheduleDialog() async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    DateTime pickedDate = now.add(const Duration(days: 1));
    TimeOfDay pickedTime = const TimeOfDay(hour: 8, minute: 0);

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: pickedDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: l10n.meetingPickScheduleDateTitle,
    );
    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: pickedTime,
      helpText: l10n.meetingPickScheduleTimeTitle,
    );
    if (selectedTime == null || !mounted) return;

    final scheduledDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (scheduledDateTime.isBefore(DateTime.now())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.meetingScheduleMustBeFuture),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    try {
      await _meetingRepository.updateMeetingStatus(
        widget.meetingId,
        ContentStatus.scheduled,
        publishAt: scheduledDateTime,
      );
      setState(() {
        _meeting = _meeting?.copyWith(
          status: ContentStatus.scheduled,
          publishAt: scheduledDateTime,
        );
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.meetingScheduledSuccess(
                DateFormatter.formatWib(scheduledDateTime),
              ),
            ),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingScheduleFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  /// Memicu promosi pertemuan terjadwal yang sudah jatuh tempo (khusus staf).
  /// Presisi jujur: promosi berjalan saat tombol/cron dipanggil, bukan tepat-menit otomatis.
  Future<void> _syncScheduledMeetings() async {
    if (_isSyncingSchedule) return;
    setState(() => _isSyncingSchedule = true);
    final l10n = AppLocalizations.of(context);
    try {
      final promoted = await _meetingRepository.syncScheduledMeetings(
        classId: _meeting?.classId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingSyncScheduleSuccess(promoted)),
            backgroundColor: AppTheme.success,
          ),
        );
        await _loadMeetingDetail();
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

  Future<void> _updateStatus(ContentStatus newStatus) async {
    final l10n = AppLocalizations.of(context);
    final statusLabel = MeetingStatusLocalization.label(newStatus, l10n);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.meetingChangeStatusConfirmTitle(statusLabel)),
        content: Text(
          newStatus == ContentStatus.published
              ? l10n.meetingChangeStatusPublishBody
              : l10n.meetingChangeStatusArchiveBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.btnConfirm),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _meetingRepository.updateMeetingStatus(
          widget.meetingId,
          newStatus,
        );
        setState(() {
          _meeting = _meeting?.copyWith(
            status: newStatus,
            clearPublishAt: true,
          );
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.meetingStatusChangedSuccess(statusLabel)),
              backgroundColor: AppTheme.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.meetingActionFailed(e.toString())),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditMeetingDialog() async {
    final meeting = _meeting;
    if (meeting == null) return;
    final l10n = AppLocalizations.of(context);

    final titleController = TextEditingController(text: meeting.title);
    final numberController = TextEditingController(text: '${meeting.number}');
    final descController = TextEditingController(
      text: meeting.description ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final updated =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.meetingEditDialogTitle),
            content: SizedBox(
              width: 440,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: numberController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.meetingNumberLabel,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return l10n.meetingNumberRequired;
                        }
                        final num = int.tryParse(v.trim());
                        if (num == null || num <= 0) {
                          return l10n.meetingNumberMustBePositive;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: l10n.meetingTitleLabel,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return l10n.meetingTitleRequired;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descController,
                      decoration: InputDecoration(
                        labelText: l10n.meetingDescriptionLabel,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.btnCancel),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    final updatedMeeting = meeting.copyWith(
                      title: titleController.text.trim(),
                      number: int.parse(numberController.text.trim()),
                      description: descController.text.trim(),
                    );
                    await _meetingRepository.updateMeeting(updatedMeeting);
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(l10n.meetingActionFailed(e.toString())),
                          backgroundColor: AppTheme.error,
                        ),
                      );
                    }
                  }
                },
                child: Text(l10n.btnSave),
              ),
            ],
          ),
        ).whenComplete(() {
          titleController.dispose();
          numberController.dispose();
          descController.dispose();
        });

    if (updated == true) {
      _loadMeetingDetail();
    }
  }

  Future<void> _showDeleteMeetingDialog() async {
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.meetingDeleteConfirmTitle),
        content: Text(l10n.meetingDeleteConfirmBody),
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
        await _meetingRepository.deleteMeeting(widget.meetingId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.meetingDeletedSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.meetingDeleteFailed(e.toString())),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _createMateriForMeeting() async {
    final meeting = _meeting;
    if (meeting == null) return;

    final selectedType = await showMaterialTypeBottomSheet(context);
    if (!mounted || selectedType == null) return;

    final result = await context.push<dynamic>(
      '/materials/new/edit?classId=${meeting.classId}&meetingId=${meeting.id}&type=$selectedType',
    );

    if (result is String && result.isNotEmpty) {
      await _meetingRepository.linkModule(meeting.id, materiId: result);
      _loadMeetingDetail();
    }
  }

  Future<void> _showAddVideoDialog() async {
    final meeting = _meeting;
    if (meeting == null) return;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => _AddVideoDialog(
        meeting: meeting,
        videoRepository: _videoRepository,
        meetingRepository: _meetingRepository,
      ),
    );

    if (created == true) {
      _loadMeetingDetail();
    }
  }

  Future<void> _showCreatePretestDialog() async {
    final meeting = _meeting;
    if (meeting == null) return;
    final l10n = AppLocalizations.of(context);

    final titleController = TextEditingController(
      text: l10n.meetingPretestDefaultTitle(meeting.number),
    );
    final durationController = TextEditingController(text: '15');
    final formKey = GlobalKey<FormState>();

    String? createdTestId;
    final created =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.meetingCreatePretestTitle),
            content: SizedBox(
              width: 440,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: l10n.meetingPretestTitleLabel,
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.meetingTitleRequired
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: durationController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.meetingDurationLabel,
                      ),
                      validator: (v) {
                        final num = int.tryParse(v?.trim() ?? '');
                        if (num == null || num <= 0) {
                          return l10n.meetingDurationMustBePositive;
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.btnCancel),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    final pretest = Pretest(
                      id: '',
                      classId: meeting.classId,
                      meetingId: meeting.id,
                      title: titleController.text.trim(),
                      duration: int.parse(durationController.text.trim()),
                      status: ContentStatus.draft,
                    );
                    final testId = await _pretestRepository.createPretest(
                      pretest,
                    );
                    await _meetingRepository.linkModule(
                      meeting.id,
                      pretestId: testId,
                    );
                    createdTestId = testId;
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(l10n.meetingActionFailed(e.toString())),
                          backgroundColor: AppTheme.error,
                        ),
                      );
                    }
                  }
                },
                child: Text(l10n.meetingSaveAndManageQuestionsBtn),
              ),
            ],
          ),
        ).whenComplete(() {
          titleController.dispose();
          durationController.dispose();
        });

    if (created == true && createdTestId != null) {
      await _loadMeetingDetail();
      if (mounted) {
        _showManageQuestionsDialog(createdTestId!, 'Pretest', true);
      }
    }
  }

  Future<void> _showCreatePosttestDialog() async {
    final meeting = _meeting;
    if (meeting == null) return;
    final l10n = AppLocalizations.of(context);

    final titleController = TextEditingController(
      text: l10n.meetingPosttestDefaultTitle(meeting.number),
    );
    final durationController = TextEditingController(text: '20');
    final formKey = GlobalKey<FormState>();

    String? createdTestId;
    final created =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.meetingCreatePosttestTitle),
            content: SizedBox(
              width: 440,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: l10n.meetingPosttestTitleLabel,
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.meetingTitleRequired
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: durationController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.meetingDurationLabel,
                      ),
                      validator: (v) {
                        final num = int.tryParse(v?.trim() ?? '');
                        if (num == null || num <= 0) {
                          return l10n.meetingDurationMustBePositive;
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.btnCancel),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    final posttest = Posttest(
                      id: '',
                      classId: meeting.classId,
                      meetingId: meeting.id,
                      title: titleController.text.trim(),
                      duration: int.parse(durationController.text.trim()),
                      status: ContentStatus.draft,
                    );
                    final testId = await _posttestRepository.createPosttest(
                      posttest,
                    );
                    await _meetingRepository.linkModule(
                      meeting.id,
                      posttestId: testId,
                    );
                    createdTestId = testId;
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(l10n.meetingActionFailed(e.toString())),
                          backgroundColor: AppTheme.error,
                        ),
                      );
                    }
                  }
                },
                child: Text(l10n.meetingSaveAndManageQuestionsBtn),
              ),
            ],
          ),
        ).whenComplete(() {
          titleController.dispose();
          durationController.dispose();
        });

    if (created == true && createdTestId != null) {
      await _loadMeetingDetail();
      if (mounted) {
        _showManageQuestionsDialog(createdTestId!, 'Post Test', false);
      }
    }
  }

  Future<void> _showCreateAssignmentForMeeting() async {
    final meeting = _meeting;
    if (meeting == null) return;

    final formData = await showDialog<AssignmentFormData>(
      context: context,
      builder: (ctx) => AssignmentFormDialog(
        preselectedMeetingId: meeting.id,
        classId: meeting.classId,
      ),
    );

    if (formData != null && mounted) {
      try {
        final newAssignment = Assignment(
          id: '',
          classId: meeting.classId,
          meetingId: meeting.id,
          title: formData.title,
          instructions: formData.instructions,
          deadline: formData.deadline,
          isGroupAssignment: formData.isGroup,
          allowLateSubmission: formData.allowLate,
          attachmentUrl: formData.attachmentUrl,
          attachmentFileName: formData.attachmentFileName,
          attachmentFileSize: formData.attachmentFileSize,
        );
        final newId = await _assignmentRepository.createAssignment(
          newAssignment,
        );
        setState(() {
          _meeting = _meeting?.copyWith(assignmentId: newId);
        });
        await _loadMeetingDetail();
      } catch (e) {
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.meetingActionFailed(e.toString())),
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
      return Scaffold(
        body: LoadingIndicator(message: l10n.meetingDetailLoading),
      );
    }

    if (_isPendingMember) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.meetingDetailTitle)),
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

    if (_errorMessage != null || _meeting == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.meetingDetailTitle)),
        body: ErrorView(
          message: _errorMessage ?? l10n.meetingNotFound,
          onRetry: _loadMeetingDetail,
        ),
      );
    }

    final meeting = _meeting!;
    final authProvider = context.watch<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final hasAvailableMaterial =
        meeting.materiId != null &&
        meeting.materiId!.isNotEmpty &&
        _linkedMaterial != null &&
        _linkedMaterial!.status == ContentStatus.published;

    final List<Widget> appBarActions = [
      if (!_isScheduledLockedForStudent)
        isDesktop
            ? OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AiTutorScreen(
                        classId: meeting.classId,
                        meetingId: meeting.id,
                        materiId: meeting.materiId,
                        materiTitle: meeting.title,
                        initialPrompt:
                            'Bisa berikan ringkasan materi untuk pertemuan "${meeting.title}"?',
                      ),
                    ),
                  );
                },
                icon: Icon(
                  Icons.auto_awesome_rounded,
                  size: 17,
                  color: context.secondaryAccent,
                ),
                label: Text(l10n.aiTutorTitle),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.textPrimaryColor,
                  side: BorderSide(color: context.borderColor),
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              )
            : IconButton(
                icon: const Icon(Icons.auto_awesome_rounded),
                tooltip: l10n.aiTutorTitle,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AiTutorScreen(
                        classId: meeting.classId,
                        meetingId: meeting.id,
                        materiId: meeting.materiId,
                        materiTitle: meeting.title,
                        initialPrompt:
                            'Bisa berikan ringkasan materi untuk pertemuan "${meeting.title}"?',
                      ),
                    ),
                  );
                },
              ),
      if (isStaff) ...[
        IconButton(
          icon: const Icon(Icons.edit_rounded),
          tooltip: l10n.meetingEditTooltip,
          onPressed: _showEditMeetingDialog,
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded),
          tooltip: l10n.meetingDeleteTooltip,
          onPressed: _showDeleteMeetingDialog,
        ),
        IconButton(
          icon: _isSyncingSchedule
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync_rounded),
          tooltip: l10n.meetingSyncTooltip,
          onPressed: _isSyncingSchedule ? null : _syncScheduledMeetings,
        ),
        PopupMenuButton<String>(
          tooltip: l10n.meetingManageStatusTooltip,
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (val) {
            if (val == 'publish') {
              _updateStatus(ContentStatus.published);
            } else if (val == 'schedule') {
              _showScheduleDialog();
            } else if (val == 'draft') {
              _updateStatus(ContentStatus.draft);
            } else if (val == 'archive') {
              _updateStatus(ContentStatus.archived);
            } else if (val == 'qr_attendance') {
              final currentUid =
                  authProvider.appUser?.uid ??
                  authProvider.firebaseUser?.uid ??
                  '';
              showDialog(
                context: context,
                builder: (_) => QrAttendanceDialog(
                  classId: meeting.classId,
                  meetingId: meeting.id,
                  meetingNumber: meeting.number,
                  meetingTitle: meeting.title,
                  lecturerUid: currentUid,
                  attendanceRepository: _attendanceRepository,
                ),
              );
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'qr_attendance',
              child: Text(l10n.meetingMenuQrAttendance),
            ),
            if (meeting.status != ContentStatus.published)
              PopupMenuItem(
                value: 'publish',
                child: Text(l10n.meetingMenuPublishNow),
              ),
            if (meeting.status != ContentStatus.scheduled)
              PopupMenuItem(
                value: 'schedule',
                child: Text(l10n.meetingMenuSchedule),
              ),
            if (meeting.status != ContentStatus.draft)
              PopupMenuItem(value: 'draft', child: Text(l10n.meetingMenuDraft)),
            if (meeting.status != ContentStatus.archived)
              PopupMenuItem(
                value: 'archive',
                child: Text(l10n.meetingMenuArchive),
              ),
          ],
        ),
      ],
      if (!isDesktop) const SizedBox(width: 8),
    ];

    final mainListView = WebSmoothScroll(
      controller: _webScrollController,
      child: ListView(
        controller: kIsWeb && isDesktop ? _webScrollController : null,
        padding: isDesktop
            ? const EdgeInsets.fromLTRB(28, 12, 28, 32)
            : const EdgeInsets.all(16.0),
        children: [
          // Header Card
          Card(
            color: context.solidContentColor,
            elevation: isDesktop ? 0 : null,
            shape: isDesktop
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                    side: BorderSide(color: context.borderColor, width: 1.2),
                  )
                : null,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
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
                        color: context.primaryAccent.withAlpha(
                          context.isDarkMode ? 32 : 20,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        l10n.meetingCardNumber(meeting.number),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: context.primaryAccent,
                        ),
                      ),
                    ),
                    _buildStatusBadge(meeting.status, l10n),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  meeting.title,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  meeting.description != null && meeting.description!.isNotEmpty
                      ? meeting.description!
                      : l10n.meetingDefaultDescription,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (meeting.status == ContentStatus.scheduled) ...[
                  const SizedBox(height: 12),
                  () {
                    final schedColor = context.isDarkMode
                        ? const Color(0xFF60A5FA)
                        : Colors.blue;
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: schedColor.withAlpha(20),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: schedColor.withAlpha(60)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 20,
                            color: schedColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.meetingScheduledBannerTitle,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: schedColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  meeting.publishAt != null
                                      ? l10n.meetingScheduledBanner(
                                          DateFormatter.formatWib(
                                            meeting.publishAt,
                                          ),
                                        )
                                      : l10n.meetingScheduledBannerFallback,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: schedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
                ],
                if (!isStaff && !_isScheduledLockedForStudent) ...[
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 280 : double.infinity,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => QrScannerDialog(
                                classId: meeting.classId,
                                meetingId: meeting.id,
                                meetingNumber: meeting.number,
                                meetingTitle: meeting.title,
                                attendanceRepository: _attendanceRepository,
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 20,
                          ),
                          label: const Text('Isi Absensi / Scan QR'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        Text(
          l10n.meetingModulesTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),

        _buildModulesSection(
          isDesktop: isDesktop,
          cards: [
            // 1. Modul Materi Card
            Builder(
              builder: (ctx) {
                final isDocument = _linkedMaterial?.isDocument == true;
                final icon = isDocument
                    ? Icons.picture_as_pdf_outlined
                    : (meeting.materiId != null
                          ? Icons.article_outlined
                          : Icons.menu_book_rounded);

                final String subtitle;
                if (meeting.materiId != null) {
                  if (isDocument) {
                    final safeName = _linkedMaterial!.resolvedFileName;
                    subtitle = l10n.meetingModuleMaterialDocumentSub(safeName);
                  } else {
                    subtitle = l10n.meetingModuleMaterialSubActive;
                  }
                } else {
                  subtitle = isStaff
                      ? l10n.meetingModuleMaterialSubStaffEmpty
                      : l10n.meetingModuleMaterialSubStudentEmpty;
                }

                return _buildModuleCard(
                  title: l10n.meetingModuleMaterialTitle,
                  subtitle: subtitle,
                  icon: icon,
                  accentColor: AppTheme.primary,
                  isAvailable: meeting.materiId != null || isStaff,
                  actionLabel: meeting.materiId != null
                      ? l10n.meetingModuleMaterialActionOpen
                      : l10n.meetingModuleMaterialActionCreate,
                  onTap: () async {
                    if (_isScheduledLockedForStudent) {
                      _showScheduledLockNotice();
                      return;
                    }
                    if (meeting.materiId != null) {
                      await context.push(
                        '/materials/${meeting.materiId}?classId=${meeting.classId}&meetingId=${meeting.id}',
                      );
                      if (mounted) _loadMeetingDetail();
                    } else if (isStaff) {
                      _createMateriForMeeting();
                    }
                  },
                );
              },
            ),

            // 2. Modul Pretest Card
            _buildModuleCard(
              title: l10n.meetingModulePretestTitle,
              subtitle: meeting.pretestId != null
                  ? l10n.meetingModulePretestSubActive
                  : (isStaff
                        ? l10n.meetingModulePretestSubStaffEmpty
                        : l10n.meetingModulePretestSubStudentEmpty),
              icon: Icons.quiz_outlined,
              accentColor: AppTheme.secondary,
              isAvailable: meeting.pretestId != null || isStaff,
              actionLabel: meeting.pretestId != null
                  ? l10n.meetingModulePretestActionStart
                  : l10n.meetingModulePretestActionCreate,
              secondaryActionLabel: (isStaff && meeting.pretestId != null)
                  ? l10n.meetingModulePretestManageQuestions
                  : null,
              badgeNotice: null,
              onTap: () async {
                if (_isScheduledLockedForStudent) {
                  _showScheduledLockNotice();
                  return;
                }
                if (meeting.pretestId != null) {
                  await context.push(
                    '/pretests/${meeting.pretestId}?classId=${meeting.classId}&meetingId=${meeting.id}',
                  );
                  if (mounted) _loadMeetingDetail();
                } else if (isStaff) {
                  _showCreatePretestDialog();
                }
              },
              onSecondaryTap: (isStaff && meeting.pretestId != null)
                  ? () => _showManageQuestionsDialog(
                      meeting.pretestId!,
                      'Pretest',
                      true,
                    )
                  : null,
            ),

            // 3. Modul Video Card
            _buildModuleCard(
              title: l10n.meetingModuleVideoTitle,
              subtitle: meeting.videoId != null
                  ? l10n.meetingModuleVideoSubActive
                  : (isStaff
                        ? l10n.meetingModuleVideoSubStaffEmpty
                        : l10n.meetingModuleVideoSubStudentEmpty),
              icon: Icons.play_circle_outline_rounded,
              accentColor: AppTheme.warning,
              isAvailable: meeting.videoId != null || isStaff,
              actionLabel: meeting.videoId != null
                  ? l10n.meetingModuleVideoActionWatch
                  : l10n.meetingModuleVideoActionAdd,
              onTap: () async {
                if (_isScheduledLockedForStudent) {
                  _showScheduledLockNotice();
                  return;
                }
                if (meeting.videoId != null) {
                  await context.push(
                    '/videos/${meeting.videoId}?classId=${meeting.classId}&meetingId=${meeting.id}',
                  );
                  if (mounted) _loadMeetingDetail();
                } else if (isStaff) {
                  _showAddVideoDialog();
                }
              },
            ),

            // 4. Modul Post Test Card
            _buildModuleCard(
              title: l10n.meetingModulePosttestTitle,
              subtitle: meeting.posttestId != null
                  ? l10n.meetingModulePosttestSubActive
                  : (isStaff
                        ? l10n.meetingModulePosttestSubStaffEmpty
                        : l10n.meetingModulePosttestSubStudentEmpty),
              icon: Icons.assignment_turned_in_rounded,
              accentColor: context.isDarkMode
                  ? const Color(0xFFC084FC)
                  : Colors.deepPurple,
              isAvailable: meeting.posttestId != null || isStaff,
              actionLabel: meeting.posttestId != null
                  ? l10n.meetingModulePosttestActionStart
                  : l10n.meetingModulePosttestActionCreate,
              secondaryActionLabel: (isStaff && meeting.posttestId != null)
                  ? l10n.meetingModulePretestManageQuestions
                  : null,
              badgeNotice:
                  (meeting.posttestId != null &&
                      hasAvailableMaterial &&
                      !isStaff)
                  ? l10n.meetingModulePretestBadgeNotice
                  : null,
              onTap: () async {
                if (_isScheduledLockedForStudent) {
                  _showScheduledLockNotice();
                  return;
                }
                if (meeting.posttestId != null) {
                  await context.push(
                    '/posttests/${meeting.posttestId}?classId=${meeting.classId}&meetingId=${meeting.id}',
                  );
                  if (mounted) _loadMeetingDetail();
                } else if (isStaff) {
                  _showCreatePosttestDialog();
                }
              },
              onSecondaryTap: (isStaff && meeting.posttestId != null)
                  ? () => _showManageQuestionsDialog(
                      meeting.posttestId!,
                      'Post Test',
                      false,
                    )
                  : null,
            ),

            // 5. Modul Tugas Pembelajaran Card
            _buildModuleCard(
              title: l10n.meetingModuleAssignmentTitle,
              subtitle: _linkedAssignment != null
                  ? (_linkedAssignment!.isGroupAssignment
                        ? '${l10n.assignmentGroupBadge} • ${DateFormatter.formatWib(_linkedAssignment!.deadline)}'
                        : '${l10n.assignmentIndividualBadge} • ${DateFormatter.formatWib(_linkedAssignment!.deadline)}')
                  : (isStaff
                        ? l10n.meetingModuleAssignmentSubStaffEmpty
                        : l10n.meetingModuleAssignmentSubStudentEmpty),
              icon: Icons.task_alt_rounded,
              accentColor: Colors.teal,
              isAvailable: _linkedAssignment != null || isStaff,
              actionLabel: _linkedAssignment != null
                  ? l10n.meetingModuleAssignmentActionOpen
                  : l10n.meetingModuleAssignmentActionCreate,
              onTap: () async {
                if (_isScheduledLockedForStudent) {
                  _showScheduledLockNotice();
                  return;
                }
                if (_linkedAssignment != null) {
                  await context.push(
                    '/assignments/${_linkedAssignment!.id}?classId=${meeting.classId}',
                    extra: _linkedAssignment,
                  );
                  if (mounted) _loadMeetingDetail();
                } else if (isStaff) {
                  _showCreateAssignmentForMeeting();
                }
              },
            ),
          ],
        ),
      ],
      ),
    );
    return Scaffold(
      backgroundColor: isDesktop ? context.backgroundColor : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(l10n.meetingCardNumber(meeting.number)),
              actions: appBarActions,
            ),
      body: isDesktop
          ? AppAtmosphericSkyBackdrop(
              child: ResponsiveContainer.content(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DesktopSubpageHeader(
                      title: meeting.title,
                      badgeLabel: l10n.meetingCardNumber(meeting.number),
                      subtitle: l10n.meetingDetailTitle,
                      actions: appBarActions,
                    ),
                    Expanded(child: mainListView),
                  ],
                ),
              ),
            )
          : mainListView,
    );
  }

  Widget _buildModulesSection({
    required bool isDesktop,
    required List<Widget> cards,
  }) {
    if (!isDesktop) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      final hasRight = i + 1 < cards.length;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cards[i]),
            const SizedBox(width: 16),
            Expanded(child: hasRight ? cards[i + 1] : const SizedBox.shrink()),
          ],
        ),
      );
      if (i + 2 < cards.length) {
        rows.add(const SizedBox(height: 16));
      }
    }
    return Column(children: rows);
  }

  Widget _buildModuleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool isAvailable,
    required String actionLabel,
    String? secondaryActionLabel,
    String? badgeNotice,
    required VoidCallback onTap,
    VoidCallback? onSecondaryTap,
  }) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final effectiveAccent = accentColor == AppTheme.primary
        ? context.primaryAccent
        : (accentColor == AppTheme.secondary
              ? context.secondaryAccent
              : accentColor);

    final innerContent = Padding(
      padding: EdgeInsets.all(isDesktop ? 18.0 : 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: effectiveAccent.withAlpha(context.isDarkMode ? 32 : 20),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: effectiveAccent, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    if (badgeNotice != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.secondaryAccent.withAlpha(
                            context.isDarkMode ? 32 : 20,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badgeNotice,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: context.secondaryAccent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: isAvailable ? onTap : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isAvailable
                            ? accentColor
                            : context.borderColor,
                        minimumSize: const Size(120, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: Text(
                        isAvailable
                            ? actionLabel
                            : l10n.meetingModuleNotAvailable,
                        style: TextStyle(
                          fontSize: 13,
                          color: isAvailable
                              ? Colors.white
                              : context.textSecondaryColor,
                        ),
                      ),
                    ),
                    if (secondaryActionLabel != null && onSecondaryTap != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.edit_note_rounded, size: 16),
                        label: Text(secondaryActionLabel),
                        onPressed: onSecondaryTap,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accentColor,
                          side: BorderSide(color: accentColor.withAlpha(120)),
                          minimumSize: const Size(110, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return DesktopHoverSurface(
        accentColor: effectiveAccent,
        child: innerContent,
      );
    }

    return Card(child: innerContent);
  }

  /// Menampilkan dialog daftar soal dan manajemen soal untuk Staff / Guru
  Future<void> _showManageQuestionsDialog(
    String testId,
    String testTitle,
    bool isPretest,
  ) async {
    if (ResponsiveContainer.isDesktop(context)) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          constraints: const BoxConstraints(maxWidth: 840),
          child: SizedBox(
            width: 840,
            height: MediaQuery.sizeOf(dialogContext).height * 0.85,
            child: AppLiquidGlassPanel(
              opaqueDialog: true,
              enableGlow: true,
              borderRadius: AppTheme.radiusGlass,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusGlass),
                child: _ManageQuestionsSheet(
                  testId: testId,
                  testTitle: testTitle,
                  isPretest: isPretest,
                  isDesktop: true,
                  pretestRepository: _pretestRepository,
                  posttestRepository: _posttestRepository,
                  onStatusChanged: _loadMeetingDetail,
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _ManageQuestionsSheet(
        testId: testId,
        testTitle: testTitle,
        isPretest: isPretest,
        isDesktop: false,
        pretestRepository: _pretestRepository,
        posttestRepository: _posttestRepository,
        onStatusChanged: _loadMeetingDetail,
      ),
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
        color = AppTheme.textSecondary;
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
}

class _AddVideoDialog extends StatefulWidget {
  final Meeting meeting;
  final VideoRepository videoRepository;
  final MeetingRepository meetingRepository;

  const _AddVideoDialog({
    required this.meeting,
    required this.videoRepository,
    required this.meetingRepository,
  });

  @override
  State<_AddVideoDialog> createState() => _AddVideoDialogState();
}

class _AddVideoDialogState extends State<_AddVideoDialog> {
  late final TextEditingController _urlController;
  late final TextEditingController _titleController;
  final YoutubeOembedService _oembedService = YoutubeOembedService();
  VideoProvider _selectedProvider = VideoProvider.youtube;
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  bool _isFetchingTitle = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
    _titleController = TextEditingController();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _fetchYoutubeTitle() async {
    final url = _urlController.text.trim();
    if (url.isEmpty || !url.startsWith('https://')) return;
    setState(() => _isFetchingTitle = true);
    final l10n = AppLocalizations.of(context);
    try {
      final title = await _oembedService.fetchVideoTitle(url);
      if (mounted) {
        setState(() => _isFetchingTitle = false);
        if (title != null && title.isNotEmpty) {
          _titleController.text = title;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.videoFetchSuccess),
              backgroundColor: AppTheme.success,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.videoFetchFailed(l10n.videoNotFound)),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isFetchingTitle = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.videoFetchFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    try {
      final videoItem = VideoItem(
        id: '',
        meetingId: widget.meeting.id,
        classId: widget.meeting.classId,
        url: _urlController.text.trim(),
        title: _titleController.text.trim(),
        provider: _selectedProvider,
      );
      final videoId = await widget.videoRepository.createVideo(videoItem);
      await widget.meetingRepository.linkModule(
        widget.meeting.id,
        videoId: videoId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingActionFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(l10n.meetingAddVideoTitle),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<VideoProvider>(
                isExpanded: true,
                initialValue: _selectedProvider,
                decoration: InputDecoration(
                  labelText: l10n.meetingVideoProviderLabel,
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: VideoProvider.youtube,
                    child: Text(
                      'YouTube Video',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  DropdownMenuItem(
                    value: VideoProvider.cloudinary,
                    child: Text(
                      'Cloudinary (MP4/URL)',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedProvider = val);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: l10n.meetingVideoUrlLabel,
                  hintText: _selectedProvider == VideoProvider.youtube
                      ? 'https://www.youtube.com/watch?v=...'
                      : 'https://res.cloudinary.com/...',
                  suffixIcon: _selectedProvider == VideoProvider.youtube
                      ? (_isFetchingTitle
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.auto_fix_high_rounded),
                                tooltip: l10n.videoFetchYoutubeInfo,
                                onPressed: _fetchYoutubeTitle,
                              ))
                      : null,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return l10n.meetingVideoUrlRequired;
                  }
                  if (!v.trim().startsWith('https://')) {
                    return l10n.meetingVideoUrlInvalid;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: l10n.videoTitleLabel,
                  hintText: l10n.videoTitleHint,
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? l10n.videoTitleRequired
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: Text(l10n.btnCancel),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.meetingSaveVideoBtn),
        ),
      ],
    );
  }
}

class _ManageQuestionsSheet extends StatefulWidget {
  final String testId;
  final String testTitle;
  final bool isPretest;
  final bool isDesktop;
  final PretestRepository pretestRepository;
  final PosttestRepository posttestRepository;
  final VoidCallback? onStatusChanged;

  const _ManageQuestionsSheet({
    required this.testId,
    required this.testTitle,
    required this.isPretest,
    required this.isDesktop,
    required this.pretestRepository,
    required this.posttestRepository,
    this.onStatusChanged,
  });

  @override
  State<_ManageQuestionsSheet> createState() => _ManageQuestionsSheetState();
}

class _ManageQuestionsSheetState extends State<_ManageQuestionsSheet> {
  late Future<List<Question>> _questionsFuture;
  late final WebSmoothScrollController _desktopScrollController;
  ContentStatus? _status;
  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    _desktopScrollController = WebSmoothScrollController();
    _reloadQuestions();
    _loadStatus();
  }

  @override
  void dispose() {
    _desktopScrollController.dispose();
    super.dispose();
  }

  void _reloadQuestions() {
    setState(() {
      _questionsFuture = widget.isPretest
          ? widget.pretestRepository.getQuestions(widget.testId)
          : widget.posttestRepository.getQuestions(widget.testId);
    });
  }

  Future<void> _loadStatus() async {
    try {
      if (widget.isPretest) {
        final pretest = await widget.pretestRepository.getPretest(
          widget.testId,
        );
        if (mounted) setState(() => _status = pretest?.status);
      } else {
        final posttest = await widget.posttestRepository.getPosttest(
          widget.testId,
        );
        if (mounted) setState(() => _status = posttest?.status);
      }
    } catch (_) {}
  }

  Future<void> _publish(List<Question> questions) async {
    final l10n = AppLocalizations.of(context);
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.meetingPublishMinOneQuestion),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    setState(() => _isPublishing = true);
    try {
      if (widget.isPretest) {
        await widget.pretestRepository.updatePretestStatus(
          widget.testId,
          ContentStatus.published,
        );
      } else {
        await widget.posttestRepository.updatePosttestStatus(
          widget.testId,
          ContentStatus.published,
        );
      }
      if (mounted) {
        setState(() {
          _status = ContentStatus.published;
          _isPublishing = false;
        });
        widget.onStatusChanged?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingQuizPublishedSuccess),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPublishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingPublishFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _openEditor(
    Question? existing, {
    int? visualIndex,
    int? nextIndex,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => _QuestionEditorDialog(
        testId: widget.testId,
        existing: existing,
        visualIndex: visualIndex,
        nextIndex: nextIndex,
        isPretest: widget.isPretest,
        pretestRepository: widget.pretestRepository,
        posttestRepository: widget.posttestRepository,
        onSaved: _reloadQuestions,
      ),
    );
  }

  Future<void> _openBulkImportDialog(int currentQuestionCount) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => _BulkQuestionImportDialog(
        testId: widget.testId,
        isPretest: widget.isPretest,
        pretestRepository: widget.pretestRepository,
        posttestRepository: widget.posttestRepository,
        currentQuestionCount: currentQuestionCount,
        onSaved: _reloadQuestions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isDesktop) {
      return _buildManageQuestionsContent(
        _desktopScrollController,
        isDesktop: true,
      );
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) =>
          _buildManageQuestionsContent(scrollController, isDesktop: false),
    );
  }

  Widget _buildManageQuestionsContent(
    ScrollController scrollController, {
    required bool isDesktop,
  }) {
    final l10n = AppLocalizations.of(context);

    return FutureBuilder<List<Question>>(
      future: _questionsFuture,
      builder: (context, snapshot) {
        final rawQuestions = snapshot.data ?? [];
        final isLoading = snapshot.connectionState == ConnectionState.waiting;

        final sortedQuestions = List<Question>.from(rawQuestions);
        sortedQuestions.sort((a, b) {
          if (a.orderIndex > 0 && b.orderIndex > 0) {
            final cmp = a.orderIndex.compareTo(b.orderIndex);
            if (cmp != 0) return cmp;
          } else if (a.orderIndex > 0) {
            return -1;
          } else if (b.orderIndex > 0) {
            return 1;
          }

          if (a.createdAt != null && b.createdAt != null) {
            final cmp = a.createdAt!.compareTo(b.createdAt!);
            if (cmp != 0) return cmp;
          } else if (a.createdAt != null) {
            return -1;
          } else if (b.createdAt != null) {
            return 1;
          }

          return a.id.compareTo(b.id);
        });

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24 : 20,
            vertical: isDesktop ? 20 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isDesktop)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              // Top Title Bar
              if (isDesktop)
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              l10n.meetingManageQuestionsTitle(
                                widget.testTitle,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (_status != null) ...[
                            const SizedBox(width: 8),
                            _buildQuestionStatusBadge(context, l10n),
                          ],
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              l10n.meetingQuestionCountActive(
                                sortedQuestions.length,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.textSecondaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    AppLiquidGlassButton(
                      icon: Icons.add_rounded,
                      label: l10n.meetingAddQuestionBtn,
                      isPrimary: true,
                      onPressed: () => _openEditor(
                        null,
                        nextIndex: sortedQuestions.length + 1,
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppLiquidGlassButton(
                      icon: Icons.upload_file_rounded,
                      label: l10n.questionBulkImportAction,
                      isPrimary: false,
                      onPressed: () =>
                          _openBulkImportDialog(sortedQuestions.length),
                    ),
                    if (_status == ContentStatus.draft) ...[
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _isPublishing
                            ? null
                            : () => _publish(sortedQuestions),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.success,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusPill),
                          ),
                        ),
                        child: Text(l10n.meetingPublishQuizBtn),
                      ),
                    ],
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: l10n.btnClose,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                l10n.meetingManageQuestionsTitle(
                                  widget.testTitle,
                                ),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              if (_status != null)
                                _buildQuestionStatusBadge(context, l10n),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.meetingQuestionCountActive(
                              sortedQuestions.length,
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: l10n.btnClose,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              if (!isDesktop) const SizedBox(height: 12),
              // Action Buttons Row (Responsive Wrap)
              if (!isDesktop)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.meetingAddQuestionBtn),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () => _openEditor(
                        null,
                        nextIndex: sortedQuestions.length + 1,
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: Text(l10n.questionBulkImportAction),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () =>
                          _openBulkImportDialog(sortedQuestions.length),
                    ),
                    if (_status == ContentStatus.draft)
                      ElevatedButton.icon(
                        icon: _isPublishing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.publish_rounded, size: 16),
                        label: Text(l10n.meetingPublishQuizBtn),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.success,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: _isPublishing
                            ? null
                            : () => _publish(sortedQuestions),
                      ),
                  ],
                ),
              const Divider(height: 24),
              if (isLoading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (sortedQuestions.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.quiz_outlined,
                          size: 48,
                          color: context.textSecondaryColor.withAlpha(100),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.meetingDraftNoQuestionsTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.meetingDraftNoQuestionsBody,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: Scrollbar(
                    controller: scrollController,
                    thumbVisibility: isDesktop,
                    notificationPredicate: (notification) =>
                        isDesktop && notification.depth == 0,
                    child: WebSmoothScroll(
                      controller: _desktopScrollController,
                      child: ListView.separated(
                        controller: scrollController,
                        physics:
                            isDesktop ? const ClampingScrollPhysics() : null,
                        itemCount: sortedQuestions.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final q = sortedQuestions[idx];
                          final questionAccent = context.primaryAccent;
                          return Card(
                            color: context.solidContentColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusMd),
                              side: BorderSide(
                                color: context.borderColor,
                                width: 1.1,
                              ),
                            ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: questionAccent.withAlpha(
                                        30,
                                      ),
                                      child: Text(
                                        '${idx + 1}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: questionAccent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        q.text,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Padding(
                                  padding: const EdgeInsets.only(left: 32),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: q.options.asMap().entries.map((
                                      opt,
                                    ) {
                                      final label = String.fromCharCode(
                                        65 + opt.key,
                                      );
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.backgroundColor,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: context.borderColor,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: questionAccent.withAlpha(
                                                  20,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                label,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: questionAccent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                opt.value,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      context.textPrimaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: Text(l10n.meetingEditAction),
                                      onPressed: () =>
                                          _openEditor(q, visualIndex: idx + 1),
                                    ),
                                    TextButton.icon(
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                        color: AppTheme.error,
                                      ),
                                      label: Text(
                                        l10n.meetingDeleteAction,
                                        style: const TextStyle(
                                          color: AppTheme.error,
                                        ),
                                      ),
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        if (_status ==
                                                ContentStatus.published &&
                                            sortedQuestions.length <= 1) {
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                l10n.meetingCannotDeleteLastPublished,
                                              ),
                                              backgroundColor: AppTheme.error,
                                            ),
                                          );
                                          return;
                                        }

                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (dCtx) => AlertDialog(
                                            title: Text(
                                              l10n.meetingDeleteQuestionConfirmTitle,
                                            ),
                                            content: Text(
                                              l10n.meetingDeleteQuestionConfirmBody(
                                                idx + 1,
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, false),
                                                child: Text(l10n.btnCancel),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      AppTheme.error,
                                                ),
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, true),
                                                child: Text(
                                                  l10n.meetingDeleteQuestionBtn,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true && mounted) {
                                          try {
                                            if (widget.isPretest) {
                                              await widget.pretestRepository
                                                  .deleteQuestion(
                                                    testId: widget.testId,
                                                    qid: q.id,
                                                  );
                                            } else {
                                              await widget.posttestRepository
                                                  .deleteQuestion(
                                                    testId: widget.testId,
                                                    qid: q.id,
                                                  );
                                            }
                                            _reloadQuestions();
                                          } catch (e) {
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  l10n.meetingDeleteFailed(
                                                    e.toString(),
                                                  ),
                                                ),
                                                backgroundColor: AppTheme.error,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuestionStatusBadge(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final isPublished = _status == ContentStatus.published;
    final color = widget.isDesktop
        ? (isPublished ? context.successAccent : context.warningAccent)
        : (isPublished ? AppTheme.success : AppTheme.warning);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        MeetingStatusLocalization.labelUpperCase(_status, l10n),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _QuestionEditorDialog extends StatefulWidget {
  final String testId;
  final Question? existing;
  final int? visualIndex;
  final int? nextIndex;
  final bool isPretest;
  final PretestRepository pretestRepository;
  final PosttestRepository posttestRepository;
  final VoidCallback onSaved;

  const _QuestionEditorDialog({
    required this.testId,
    required this.existing,
    this.visualIndex,
    this.nextIndex,
    required this.isPretest,
    required this.pretestRepository,
    required this.posttestRepository,
    required this.onSaved,
  });

  @override
  State<_QuestionEditorDialog> createState() => _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends State<_QuestionEditorDialog> {
  late final TextEditingController _textController;
  late final List<TextEditingController> _optionControllers;
  List<String> _legacyExtraOptions = const [];
  int _selectedCorrectIndex = 0;
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.existing?.text ?? '');

    final existingOpts = widget.existing?.options ?? [];
    // Selalu tepat 5 controller untuk pilihan A, B, C, D, E
    _optionControllers = List.generate(5, (index) {
      final initialText = index < existingOpts.length
          ? existingOpts[index]
          : '';
      return TextEditingController(text: initialText);
    });

    if (existingOpts.length > 5) {
      _legacyExtraOptions = existingOpts.sublist(5);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);

    final optionsList = [
      ..._optionControllers.map((c) => c.text.trim()),
      ..._legacyExtraOptions,
    ];

    int? resolvedOrderIndex;
    if (widget.existing != null) {
      if (widget.existing!.orderIndex > 0) {
        resolvedOrderIndex = widget.existing!.orderIndex;
      } else if (widget.visualIndex != null && widget.visualIndex! > 0) {
        resolvedOrderIndex = widget.visualIndex!;
      }
    } else {
      resolvedOrderIndex = widget.nextIndex;
    }

    // Selalu gunakan bobot seragam 10 poin secara mutlak (equal weight)
    final question = Question(
      id: widget.existing?.id ?? '',
      text: _textController.text.trim(),
      options: optionsList,
      points: 10,
      tag: 'general',
      orderIndex: resolvedOrderIndex ?? 0,
    );

    try {
      if (widget.isPretest) {
        await widget.pretestRepository.saveQuestionAndKey(
          testId: widget.testId,
          question: question,
          correctOptionIndex: _selectedCorrectIndex,
          orderIndex: resolvedOrderIndex,
        );
      } else {
        await widget.posttestRepository.saveQuestionAndKey(
          testId: widget.testId,
          question: question,
          correctOptionIndex: _selectedCorrectIndex,
          orderIndex: resolvedOrderIndex,
        );
      }
      if (mounted) Navigator.pop(context);
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingActionFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? l10n.meetingAddQuestionDialogTitle
            : l10n.meetingEditQuestionDialogTitle,
      ),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _textController,
                  decoration: InputDecoration(
                    labelText: l10n.meetingQuestionTextLabel,
                    hintText: l10n.meetingQuestionTextHint,
                  ),
                  maxLines: 3,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.meetingQuestionTextRequired
                      : null,
                ),
                const SizedBox(height: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.meetingOptionsSectionTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.meetingOptionsSectionSubtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._optionControllers.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final ctrl = entry.value;
                  final label = String.fromCharCode(65 + idx);
                  final isKey = _selectedCorrectIndex == idx;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isKey
                            ? AppTheme.success.withAlpha(20)
                            : context.backgroundColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isKey
                              ? AppTheme.success.withAlpha(120)
                              : context.borderColor,
                          width: isKey ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          // ignore: deprecated_member_use
                          Radio<int>(
                            value: idx,
                            // ignore: deprecated_member_use
                            groupValue: _selectedCorrectIndex,
                            // ignore: deprecated_member_use
                            onChanged: (val) {
                              setState(() {
                                _selectedCorrectIndex = val ?? 0;
                              });
                            },
                          ),
                          Expanded(
                            child: TextFormField(
                              controller: ctrl,
                              decoration: InputDecoration(
                                labelText: isKey
                                    ? l10n.meetingOptionLabelKey(label)
                                    : l10n.meetingOptionLabelRegular(label),
                                labelStyle: TextStyle(
                                  color: isKey
                                      ? AppTheme.success
                                      : context.textSecondaryColor,
                                  fontWeight: isKey
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? l10n.meetingOptionRequired(label)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (_legacyExtraOptions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.backgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.meetingLegacyOptionsTitle,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: context.textSecondaryColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ..._legacyExtraOptions.asMap().entries.map((e) {
                          final label = String.fromCharCode(
                            70 + e.key,
                          ); // F, G, ...
                          return Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '$label. ${e.value}',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondaryColor,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(l10n.btnCancel),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.btnSave),
        ),
      ],
    );
  }
}

class _BulkQuestionImportDialog extends StatefulWidget {
  final String testId;
  final bool isPretest;
  final PretestRepository pretestRepository;
  final PosttestRepository posttestRepository;
  final int currentQuestionCount;
  final VoidCallback onSaved;

  const _BulkQuestionImportDialog({
    required this.testId,
    required this.isPretest,
    required this.pretestRepository,
    required this.posttestRepository,
    required this.currentQuestionCount,
    required this.onSaved,
  });

  @override
  State<_BulkQuestionImportDialog> createState() =>
      _BulkQuestionImportDialogState();
}

class _BulkQuestionImportDialogState extends State<_BulkQuestionImportDialog> {
  final TextEditingController _textController = TextEditingController();
  BulkParseResult _parseResult = const BulkParseResult(
    questions: [],
    errors: [],
  );
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      if (mounted) {
        setState(() {
          _parseResult = const BulkParseResult(questions: [], errors: []);
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _parseResult = QuestionBulkParser.parse(text);
      });
    }
  }

  void _insertSampleTemplate(String sample) {
    _textController.text = sample;
    _textController.selection = TextSelection.fromPosition(
      TextPosition(offset: sample.length),
    );
  }

  Future<void> _submit() async {
    if (!_parseResult.isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);

    try {
      final startOrder = widget.currentQuestionCount + 1;
      final count = widget.isPretest
          ? await widget.pretestRepository.saveQuestionsBatch(
              testId: widget.testId,
              questions: _parseResult.questions,
              startOrderIndex: startOrder,
            )
          : await widget.posttestRepository.saveQuestionsBatch(
              testId: widget.testId,
              questions: _parseResult.questions,
              startOrderIndex: startOrder,
            );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.questionBulkImportSuccessToast(count)),
            backgroundColor: AppTheme.success,
          ),
        );
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.meetingActionFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.upload_file_rounded, color: context.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.questionBulkImportTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.questionBulkImportFormatSupport,
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 10),
              // Template Buttons
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    icon: const Icon(
                      Icons.format_list_bulleted_rounded,
                      size: 14,
                    ),
                    label: Text(l10n.questionBulkImportSampleAiken),
                    onPressed: () => _insertSampleTemplate(
                      QuestionBulkParser.sampleAikenTemplate,
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    icon: const Icon(Icons.data_object_rounded, size: 14),
                    label: Text(l10n.questionBulkImportSampleJson),
                    onPressed: () => _insertSampleTemplate(
                      QuestionBulkParser.sampleJsonTemplate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _textController,
                maxLines: 10,
                decoration: InputDecoration(
                  hintText: l10n.questionBulkImportHint,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.all(12),
                ),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
              const SizedBox(height: 12),
              // Real-time Preview / Error Card
              if (_textController.text.trim().isNotEmpty) ...[
                if (_parseResult.hasErrors) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withAlpha(20),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.error.withAlpha(80)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: AppTheme.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.questionBulkImportErrorsFound(
                                _parseResult.errors.length,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: AppTheme.error,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ..._parseResult.errors.map(
                          (err) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              '• $err',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.error,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_parseResult.isValid) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withAlpha(20),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.success.withAlpha(80)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: AppTheme.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.questionBulkImportValidCount(
                              _parseResult.questions.length,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: AppTheme.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(l10n.btnCancel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: (_parseResult.isValid && !_isSaving) ? _submit : null,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _parseResult.questions.isNotEmpty
                      ? l10n.questionBulkImportSubmitBtn(
                          _parseResult.questions.length,
                        )
                      : l10n.questionBulkImportAction,
                ),
        ),
      ],
    );
  }
}
