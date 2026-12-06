import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../models/app_user.dart';
import '../../../models/attendance_record.dart';
import '../../../models/class_member.dart';
import '../../../models/classroom.dart';
import '../../../models/meeting.dart';
import '../../../repositories/attendance_repository.dart';
import '../../common/loading_indicator.dart';
import '../../widgets/responsive_container.dart';
import '../../widgets/web_smooth_scroll.dart';
import 'qr_attendance_dialog.dart';
import 'qr_scanner_dialog.dart';

class ClassAttendanceTab extends StatefulWidget {
  final Classroom classroom;
  final List<Meeting> meetings;
  final List<ClassMember> members;
  final bool isOwner;
  final bool isStaff;
  final String currentUid;
  final AttendanceRepository attendanceRepository;

  const ClassAttendanceTab({
    super.key,
    required this.classroom,
    required this.meetings,
    required this.members,
    required this.isOwner,
    required this.isStaff,
    required this.currentUid,
    required this.attendanceRepository,
  });

  @override
  State<ClassAttendanceTab> createState() => _ClassAttendanceTabState();
}

class _ClassAttendanceTabState extends State<ClassAttendanceTab> {
  String? _selectedMeetingId;
  bool _isLoading = true;
  String? _errorMessage;

  // State untuk Dosen
  List<AttendanceRecord> _meetingAttendance = [];
  final Map<String, AttendanceStatus> _editedStatuses = {};
  bool _isSavingBatch = false;

  // State untuk Mahasiswa
  List<AttendanceRecord> _studentHistory = [];
  final WebSmoothScrollController _webScrollController =
      WebSmoothScrollController();

  @override
  void dispose() {
    _webScrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.meetings.isNotEmpty) {
      _selectedMeetingId = widget.meetings.first.id;
    }
    _loadAttendanceData();
  }

  @override
  void didUpdateWidget(covariant ClassAttendanceTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.meetings != widget.meetings) {
      if (_selectedMeetingId == null && widget.meetings.isNotEmpty) {
        _selectedMeetingId = widget.meetings.first.id;
      }
      _loadAttendanceData();
    }
  }

  Future<void> _loadAttendanceData({bool keepPending = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      if (!keepPending) _editedStatuses.clear();
    });

    try {
      if (widget.isStaff) {
        if (_selectedMeetingId != null && _selectedMeetingId!.isNotEmpty) {
          final list = await widget.attendanceRepository.getAttendanceForMeeting(_selectedMeetingId!);
          if (mounted) {
            setState(() {
              _meetingAttendance = list;
              _isLoading = false;
            });
          }
        } else {
          if (mounted) {
            setState(() {
              _meetingAttendance = [];
              _isLoading = false;
            });
          }
        }
      } else {
        final list = await widget.attendanceRepository.getStudentAttendanceForClass(
          classId: widget.classroom.id,
          studentId: widget.currentUid,
        );
        if (mounted) {
          setState(() {
            _studentHistory = list;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data absensi: $e';
          _isLoading = false;
        });
      }
    }
  }

  List<ClassMember> get _studentMembers {
    return widget.members.where((m) => m.accountType == AccountType.mahasiswa || m.accountType == AccountType.umum).toList();
  }

  Meeting? get _currentMeeting {
    if (_selectedMeetingId == null) return null;
    try {
      return widget.meetings.firstWhere((m) => m.id == _selectedMeetingId);
    } catch (_) {
      return widget.meetings.isNotEmpty ? widget.meetings.first : null;
    }
  }

  AttendanceStatus? _getStatusForStudent(String studentUid) {
    if (_editedStatuses.containsKey(studentUid)) {
      return _editedStatuses[studentUid];
    }
    try {
      final rec = _meetingAttendance.firstWhere((r) => r.studentId == studentUid);
      return rec.status;
    } catch (_) {
      return null;
    }
  }

  AttendanceRecord? _getRecordForStudent(String studentUid) {
    try {
      return _meetingAttendance.firstWhere((r) => r.studentId == studentUid);
    } catch (_) {
      return null;
    }
  }

  void _onStatusChanged(String studentUid, AttendanceStatus newStatus) {
    setState(() {
      _editedStatuses[studentUid] = newStatus;
    });
  }

  Future<void> _saveAllChanges() async {
    final meeting = _currentMeeting;
    if (meeting == null || _editedStatuses.isEmpty) return;

    setState(() => _isSavingBatch = true);

    try {
      final recordsToSave = <AttendanceRecord>[];
      for (final entry in _editedStatuses.entries) {
        final studentUid = entry.key;
        final status = entry.value;
        final member = widget.members.cast<ClassMember?>().firstWhere(
              (m) => m?.uid == studentUid,
              orElse: () => null,
            );
        final existingRecord = _getRecordForStudent(studentUid);

        recordsToSave.add(
          AttendanceRecord(
            id: AttendanceRecord.generateId(meetingId: meeting.id, studentId: studentUid),
            classId: widget.classroom.id,
            meetingId: meeting.id,
            studentId: studentUid,
            studentNameSnapshot: member?.displayName ?? existingRecord?.studentNameSnapshot ?? 'Mahasiswa',
            status: status,
            attendanceMethod: existingRecord?.attendanceMethod ?? AttendanceMethod.manual,
            recordedAt: existingRecord?.recordedAt,
            recordedBy: existingRecord?.recordedBy,
          ),
        );
      }

      await widget.attendanceRepository.saveBatchAttendance(
        classId: widget.classroom.id,
        meetingId: meeting.id,
        records: recordsToSave,
        actorUid: widget.currentUid,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan absensi berhasil disimpan ke Firestore!'),
            backgroundColor: AppTheme.success,
          ),
        );
        _editedStatuses.clear();
        await _loadAttendanceData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan absensi: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingBatch = false);
    }
  }

  void _showQrSessionDialog() {
    final meeting = _currentMeeting;
    if (meeting == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => QrAttendanceDialog(
        classId: widget.classroom.id,
        meetingId: meeting.id,
        meetingNumber: meeting.number,
        meetingTitle: meeting.title,
        lecturerUid: widget.currentUid,
        attendanceRepository: widget.attendanceRepository,
      ),
    ).then((_) {
      _loadAttendanceData(keepPending: true);
    });
  }

  void _showScanDialog(Meeting meeting) {
    showDialog(
      context: context,
      builder: (ctx) => QrScannerDialog(
        classId: widget.classroom.id,
        meetingId: meeting.id,
        meetingNumber: meeting.number,
        meetingTitle: meeting.title,
        attendanceRepository: widget.attendanceRepository,
        onAttendanceSuccess: () {
          _loadAttendanceData();
        },
      ),
    ).then((_) {
      _loadAttendanceData();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.meetings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.event_busy_rounded, size: 48, color: context.textSecondaryColor.withAlpha(128)),
              const SizedBox(height: 12),
              Text('Belum Ada Pertemuan', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                widget.isStaff
                    ? 'Buat pertemuan terlebih dahulu pada tab Pertemuan untuk mulai mencatat absensi.'
                    : 'Pengajar belum membuat pertemuan pada kelas ini.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppTheme.error),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.error, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _loadAttendanceData(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.isStaff) {
      return _buildStaffView();
    } else {
      return _buildStudentView();
    }
  }

  // ==========================================================================
  // STAFF / DOSEN VIEW
  // ==========================================================================
  Widget _buildStaffView() {
    final meeting = _currentMeeting;
    final students = _studentMembers;

    // Hitung ringkasan KPI
    int countHadir = 0;
    int countTidakHadir = 0;
    int countSakit = 0;
    int countIzin = 0;
    int countBelumDiisi = 0;

    for (final student in students) {
      final status = _getStatusForStudent(student.uid);
      if (status == AttendanceStatus.hadir) {
        countHadir++;
      } else if (status == AttendanceStatus.tidakHadir) {
        countTidakHadir++;
      } else if (status == AttendanceStatus.sakit) {
        countSakit++;
      } else if (status == AttendanceStatus.izin) {
        countIzin++;
      } else {
        countBelumDiisi++;
      }
    }

    final hasPendingChanges = _editedStatuses.isNotEmpty;
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;
    final primaryAccent = context.primaryAccent;
    final successAccent = context.successAccent;
    final warningAccent = context.warningAccent;
    final errorAccent = context.errorAccent;
    final indigoAccent = context.secondaryAccent;
    final purpleAccent = context.primaryAccent;

    return Column(
      children: [
        // Meeting Selector & Actions Bar
        Container(
          margin: isDesktop
              ? const EdgeInsets.fromLTRB(28, 12, 28, 0)
              : EdgeInsets.zero,
          padding: isDesktop
              ? const EdgeInsets.symmetric(horizontal: 18, vertical: 14)
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: isDesktop
              ? BoxDecoration(
                  color: context.solidContentColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                  border: Border.all(
                    color: context.strongBorderColor.withValues(alpha: 0.40),
                    width: 1.2,
                  ),
                )
              : BoxDecoration(
                  color: context.surfaceColor,
                  border:
                      Border(bottom: BorderSide(color: context.borderColor)),
                ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: context.tintedSurfaceColor,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: context.borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedMeetingId,
                          icon: const Icon(Icons.arrow_drop_down_rounded),
                          items: widget.meetings.map((m) {
                            return DropdownMenuItem<String>(
                              value: m.id,
                              child: Text(
                                'P${m.number}: ${m.title}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null && val != _selectedMeetingId) {
                              setState(() {
                                _selectedMeetingId = val;
                              });
                              _loadAttendanceData();
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Tombol Sesi QR
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                    tooltip: 'Buka Sesi QR Absensi',
                    onPressed: meeting != null && widget.classroom.isActive ? _showQrSessionDialog : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // KPI Summary Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildKpiChip('Hadir', countHadir, successAccent),
                    const SizedBox(width: 6),
                    _buildKpiChip('Izin', countIzin, indigoAccent),
                    const SizedBox(width: 6),
                    _buildKpiChip('Sakit', countSakit, warningAccent),
                    const SizedBox(width: 6),
                    _buildKpiChip('Tidak Hadir', countTidakHadir, errorAccent),
                    const SizedBox(width: 6),
                    _buildKpiChip('Belum Diisi', countBelumDiisi, context.textSecondaryColor),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Unsaved Changes Alert Banner
        if (hasPendingChanges)
          Container(
            margin: isDesktop ? const EdgeInsets.fromLTRB(28, 10, 28, 0) : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: warningAccent.withAlpha(isDark ? 34 : 30),
              borderRadius: isDesktop ? BorderRadius.circular(12) : null,
              border: isDesktop ? Border.all(color: warningAccent.withAlpha(90)) : null,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: warningAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_editedStatuses.length} perubahan belum disimpan',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: warningAccent),
                  ),
                ),
                ElevatedButton(
                  onPressed: _isSavingBatch ? null : _saveAllChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.warning,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(80, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: _isSavingBatch
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Simpan', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),

        // Student Attendance List
        Expanded(
          child: _isLoading
              ? const LoadingIndicator(message: 'Memuat data kehadiran...')
              : students.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada mahasiswa terdaftar di kelas ini.',
                        style: TextStyle(color: context.textSecondaryColor),
                      ),
                    )
                    : Builder(
                        builder: (context) {
                          final listView = WebSmoothScroll(
                            controller: _webScrollController,
                            child: ListView.separated(
                              controller: kIsWeb && isDesktop
                                  ? _webScrollController
                                  : null,
                              padding: isDesktop
                                  ? const EdgeInsets.symmetric(vertical: 6)
                                  : const EdgeInsets.all(16),
                          itemCount: students.length,
                          separatorBuilder: (_, _) => Divider(height: 1, color: context.borderColor),
                          itemBuilder: (context, index) {
                            final student = students[index];
                            final currentStatus = _getStatusForStudent(student.uid);
                            final record = _getRecordForStudent(student.uid);

                            return Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isDesktop ? 18 : 0,
                                vertical: isDesktop ? 12 : 8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: primaryAccent.withAlpha(isDark ? 34 : 20),
                                        child: Text(
                                          '${index + 1}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: primaryAccent,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              student.displayName,
                                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                                            ),
                                            if (student.nim != null && student.nim!.trim().isNotEmpty)
                                              Text(
                                                'NIM: ${student.nim}',
                                                style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (record != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: (record.attendanceMethod == AttendanceMethod.qr ? purpleAccent : primaryAccent).withAlpha(isDark ? 34 : 20),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            record.attendanceMethod == AttendanceMethod.qr ? 'QR' : 'Manual',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: record.attendanceMethod == AttendanceMethod.qr ? purpleAccent : primaryAccent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // 4-Pilihan Status Segment
                                  Row(
                                    children: [
                                      _buildStatusToggleBtn(student.uid, AttendanceStatus.hadir, 'Hadir', currentStatus),
                                      const SizedBox(width: 6),
                                      _buildStatusToggleBtn(student.uid, AttendanceStatus.izin, 'Izin', currentStatus),
                                      const SizedBox(width: 6),
                                      _buildStatusToggleBtn(student.uid, AttendanceStatus.sakit, 'Sakit', currentStatus),
                                      const SizedBox(width: 6),
                                      _buildStatusToggleBtn(student.uid, AttendanceStatus.tidakHadir, 'Tidak Hadir', currentStatus),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                          ),
                        );

                        if (!isDesktop) return listView;

                        return Padding(
                          padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
                          child: Container(
                            decoration: BoxDecoration(
                              color: context.solidContentColor,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusLg),
                              border: Border.all(
                                color: context.strongBorderColor.withValues(
                                  alpha: 0.40,
                                ),
                                width: 1.2,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: listView,
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildKpiChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(50)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusToggleBtn(
    String studentUid,
    AttendanceStatus status,
    String label,
    AttendanceStatus? currentStatus,
  ) {
    final isSelected = currentStatus == status;
    final isDark = context.isDarkMode;
    final Color color;
    switch (status) {
      case AttendanceStatus.hadir:
        color = context.successAccent;
        break;
      case AttendanceStatus.izin:
        color = isDark ? const Color(0xFF818CF8) : Colors.indigo;
        break;
      case AttendanceStatus.sakit:
        color = context.warningAccent;
        break;
      case AttendanceStatus.tidakHadir:
        color = context.errorAccent;
        break;
    }

    return Expanded(
      child: InkWell(
        onTap: () => _onStatusChanged(studentUid, status),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? color : color.withAlpha(15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : color.withAlpha(40),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : color,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // STUDENT VIEW (RIWAYAT ABSENSI PRIBADI MAHASISWA)
  // ==========================================================================
  Widget _buildStudentView() {
    if (_isLoading) {
      return const LoadingIndicator(message: 'Memuat riwayat kehadiran Anda...');
    }

    final totalMeetings = widget.meetings.length;
    int attendedCount = 0;
    final Map<String, AttendanceRecord> recordByMeeting = {};

    for (final rec in _studentHistory) {
      recordByMeeting[rec.meetingId] = rec;
      if (rec.status == AttendanceStatus.hadir) {
        attendedCount++;
      }
    }

    final percentage = totalMeetings > 0 ? (attendedCount / totalMeetings * 100).round() : 0;
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final isDark = context.isDarkMode;
    final primaryAccent = context.primaryAccent;
    final badgeAccent = percentage >= 75 ? context.successAccent : context.warningAccent;

    return WebSmoothScroll(
      controller: _webScrollController,
      child: ListView(
        controller: kIsWeb && isDesktop ? _webScrollController : null,
        padding: isDesktop
            ? const EdgeInsets.fromLTRB(28, 12, 28, 32)
            : const EdgeInsets.all(16),
        children: [
          // KPI Capaian Kehadiran Pribadi
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.solidContentColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(
                color: context.strongBorderColor.withValues(alpha: 0.40),
                width: 1.2,
              ),
            ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tingkat Kehadiran Anda',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$attendedCount dari $totalMeetings Pertemuan Hadir',
                      style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: badgeAccent.withAlpha(isDark ? 34 : 25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: badgeAccent.withAlpha(isDark ? 90 : 60),
                  ),
                ),
                child: Text(
                  '$percentage%',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: badgeAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'Daftar Pertemuan Kelas',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),

        ...widget.meetings.map((meeting) {
          final record = recordByMeeting[meeting.id];
          final AttendanceStatus? status = record?.status;

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            elevation: isDesktop ? 0 : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(isDesktop ? 16 : 12),
              side: isDesktop ? BorderSide(color: context.borderColor) : BorderSide.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: primaryAccent.withAlpha(isDark ? 34 : 20),
                    child: Text(
                      'P${meeting.number}',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: primaryAccent),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meeting.title,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormatter.formatWib(meeting.date),
                          style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                        ),
                        if (record != null && record.recordedAt != null)
                          Text(
                            'Dicatat: ${DateFormatter.formatWib(record.recordedAt!)} (${record.attendanceMethod == AttendanceMethod.qr ? 'QR' : 'Manual'})',
                            style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (status != null)
                    _buildStudentStatusBadge(status)
                  else ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(64, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => _showScanDialog(meeting),
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 14),
                      label: const Text('Isi Absen'),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
        ],
      ),
    );
  }

  Widget _buildStudentStatusBadge(AttendanceStatus status) {
    final isDark = context.isDarkMode;
    Color color;
    String label;
    switch (status) {
      case AttendanceStatus.hadir:
        color = context.successAccent;
        label = 'Hadir';
        break;
      case AttendanceStatus.izin:
        color = context.secondaryAccent;
        label = 'Izin';
        break;
      case AttendanceStatus.sakit:
        color = context.warningAccent;
        label = 'Sakit';
        break;
      case AttendanceStatus.tidakHadir:
        color = context.errorAccent;
        label = 'Tidak Hadir';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 34 : 20),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(isDark ? 90 : 60)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}
