import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/class_member.dart';
import '../models/classroom.dart';
import '../models/content_status.dart';
import '../models/meeting.dart';
import '../repositories/assignment_repository.dart';
import '../repositories/class_repository.dart';
import '../repositories/material_repository.dart';
import '../repositories/meeting_repository.dart';

enum DeadlineType {
  assignment('Tugas'),
  pretest('Pretest'),
  posttest('Posttest');

  final String label;
  const DeadlineType(this.label);
}

class DashboardDeadlineItem {
  final String id;
  final String title;
  final DeadlineType type;
  final DateTime deadline;
  final String classId;
  final String? meetingId;

  const DashboardDeadlineItem({
    required this.id,
    required this.title,
    required this.type,
    required this.deadline,
    required this.classId,
    this.meetingId,
  });

  Duration get timeRemaining => deadline.difference(DateTime.now());
  bool get isExpired => DateTime.now().isAfter(deadline);
  bool get isUrgent => timeRemaining.inHours < 24 && !isExpired;
  bool get isApproaching => timeRemaining.inDays < 3 && !isExpired;
}

class StudentDashboardStats {
  final double progress; // 0.0 - 1.0
  final int completedActivities;
  final int totalActivities;
  final int completedMaterials;
  final int totalMaterials;
  final int completedQuizzes;
  final int totalQuizzes;
  final int completedAssignments;
  final int totalAssignments;
  final double? averageScore;

  const StudentDashboardStats({
    required this.progress,
    required this.completedActivities,
    required this.totalActivities,
    required this.completedMaterials,
    required this.totalMaterials,
    required this.completedQuizzes,
    required this.totalQuizzes,
    required this.completedAssignments,
    required this.totalAssignments,
    this.averageScore,
  });

  factory StudentDashboardStats.empty() {
    return const StudentDashboardStats(
      progress: 0.0,
      completedActivities: 0,
      totalActivities: 0,
      completedMaterials: 0,
      totalMaterials: 0,
      completedQuizzes: 0,
      totalQuizzes: 0,
      completedAssignments: 0,
      totalAssignments: 0,
      averageScore: null,
    );
  }
}

class TeacherDashboardStats {
  final int activeMeetingsCount;
  final int activeStudentsCount;
  final int totalEvaluationsCount;
  final int totalAssignmentsCount;

  const TeacherDashboardStats({
    required this.activeMeetingsCount,
    required this.activeStudentsCount,
    required this.totalEvaluationsCount,
    required this.totalAssignmentsCount,
  });

  factory TeacherDashboardStats.empty() {
    return const TeacherDashboardStats(
      activeMeetingsCount: 0,
      activeStudentsCount: 0,
      totalEvaluationsCount: 0,
      totalAssignmentsCount: 0,
    );
  }
}

class _CacheEntry<T> {
  final T data;
  final DateTime timestamp;
  _CacheEntry(this.data) : timestamp = DateTime.now();

  bool isFresh(Duration ttl) => DateTime.now().difference(timestamp) < ttl;
}

class DashboardStatsService {
  final MeetingRepository _meetingRepository;
  final ClassRepository _classRepository;
  final AssignmentRepository _assignmentRepository;
  final MaterialRepository _materialRepository;
  final FirebaseFirestore? _firestore;

  static final Map<String, _CacheEntry<StudentDashboardStats>> _studentCache = {};
  static final Map<String, _CacheEntry<TeacherDashboardStats>> _teacherCache = {};
  static const Duration _defaultTtl = Duration(minutes: 3);

  DashboardStatsService({
    MeetingRepository? meetingRepository,
    ClassRepository? classRepository,
    AssignmentRepository? assignmentRepository,
    MaterialRepository? materialRepository,
    FirebaseFirestore? firestore,
  })  : _meetingRepository = meetingRepository ?? MeetingRepository(),
        _classRepository = classRepository ?? ClassRepository(),
        _assignmentRepository = assignmentRepository ?? AssignmentRepository(),
        _materialRepository = materialRepository ?? MaterialRepository(),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  /// Menghapus cache saat pull-to-refresh
  static void clearCache([String? classId]) {
    if (classId != null) {
      _studentCache.removeWhere((k, _) => k.startsWith('$classId:'));
      _teacherCache.remove(classId);
    } else {
      _studentCache.clear();
      _teacherCache.clear();
    }
  }

  /// Menghitung statistik pembelajaran mahasiswa dengan proteksi anti-anomali:
  /// 1. EKSPLISIT mengecualikan video_id dari penyebut (karena tidak ada view tracker)
  /// 2. Pembilang dihitung dari IRISAN (intersection) ID modul pada pertemuan Published saja
  /// 3. Hasil dibatasi .clamp(0.0, 1.0)
  Future<StudentDashboardStats> getStudentStats({
    required String classId,
    required String uid,
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$classId:$uid';
    if (!forceRefresh && _studentCache.containsKey(cacheKey)) {
      final entry = _studentCache[cacheKey]!;
      if (entry.isFresh(_defaultTtl)) {
        return entry.data;
      }
    }

    try {
      // 1. Ambil pertemuan yang berstatus Published/Scheduled
      final meetings = await _meetingRepository.getMeetingsByClass(classId, isStaff: false);

      // Ambil kumpulan modul dari pertemuan Published
      final activePretestIds = <String>{};
      final activePosttestIds = <String>{};
      final activeMateriIds = <String>{};
      final meetingsWithMateri = <Meeting>[];

      for (final m in meetings) {
        if (m.pretestId != null && m.pretestId!.trim().isNotEmpty) {
          activePretestIds.add(m.pretestId!.trim());
        }
        if (m.posttestId != null && m.posttestId!.trim().isNotEmpty) {
          activePosttestIds.add(m.posttestId!.trim());
        }
        if (m.materiId != null && m.materiId!.trim().isNotEmpty) {
          activeMateriIds.add(m.materiId!.trim());
          meetingsWithMateri.add(m);
        }
        // video_id DIABAIKAN dari penyebut sesuai rancangan anti-anomali
      }

      // 2. Ambil tugas (assignments)
      final assignments = await _assignmentRepository.getAssignmentsByClass(classId);
      final assignmentIds = assignments.map((a) => a.id).toSet();

      // 3. Ambil nilai tes siswa (pretest_scores & posttest_scores)
      final studentScores = await _classRepository.getStudentScores(classId: classId, uid: uid);

      // 4. Periksa pembacaan materi via materi_views (hanya untuk pertemuan yang memiliki materi)
      final openedMateriIds = <String>{};
      if (meetingsWithMateri.isNotEmpty) {
        final viewChecks = await Future.wait(
          meetingsWithMateri.map((m) async {
            try {
              final opened = await _materialRepository.hasOpenedMateri(
                classId: classId,
                meetingId: m.id,
                uid: uid,
              );
              return opened ? m.materiId!.trim() : null;
            } catch (_) {
              return null;
            }
          }),
        );
        for (final mId in viewChecks) {
          if (mId != null) openedMateriIds.add(mId);
        }
      }

      // 5. Periksa pengumpulan tugas siswa
      final submittedAssignmentIds = <String>{};
      if (assignments.isNotEmpty) {
        final subChecks = await Future.wait(
          assignments.map((a) async {
            try {
              final sub = await _assignmentRepository.getSubmission(
                classId: classId,
                assignmentId: a.id,
                submissionId: uid,
              );
              return (sub != null && sub.fileUrl.isNotEmpty) ? a.id : null;
            } catch (_) {
              return null;
            }
          }),
        );
        for (final aId in subChecks) {
          if (aId != null) submittedAssignmentIds.add(aId);
        }
      }

      // 6. Hitung pembilang via IRISAN dengan modul aktif pertemuan
      final donePretests = activePretestIds.where((id) => studentScores.containsKey('pre_$id')).length;
      final donePosttests = activePosttestIds.where((id) => studentScores.containsKey('post_$id')).length;
      final doneMaterials = activeMateriIds.intersection(openedMateriIds).length;
      final doneAssignments = assignmentIds.intersection(submittedAssignmentIds).length;

      final totalQuizzes = activePretestIds.length + activePosttestIds.length;
      final doneQuizzes = donePretests + donePosttests;

      final totalActivities = activeMateriIds.length + totalQuizzes + assignmentIds.length;
      final completedActivities = (doneMaterials + doneQuizzes + doneAssignments).clamp(0, totalActivities);

      final double progress = totalActivities > 0
          ? (completedActivities / totalActivities).clamp(0.0, 1.0)
          : 0.0;

      // 7. Hitung rata-rata nilai (hanya dari kuis/tugas yang sudah memiliki nilai valid)
      final List<double> validScores = [];
      studentScores.forEach((key, score) {
        // Ambil hanya jika tes ID tersebut adalah bagian dari modul aktif
        final isPre = key.startsWith('pre_') && activePretestIds.contains(key.substring(4));
        final isPost = key.startsWith('post_') && activePosttestIds.contains(key.substring(5));
        if (isPre || isPost) {
          validScores.add(score);
        }
      });

      final averageScore = validScores.isNotEmpty
          ? validScores.reduce((a, b) => a + b) / validScores.length
          : null;

      final stats = StudentDashboardStats(
        progress: progress,
        completedActivities: completedActivities,
        totalActivities: totalActivities,
        completedMaterials: doneMaterials,
        totalMaterials: activeMateriIds.length,
        completedQuizzes: doneQuizzes,
        totalQuizzes: totalQuizzes,
        completedAssignments: doneAssignments,
        totalAssignments: assignmentIds.length,
        averageScore: averageScore,
      );

      _studentCache[cacheKey] = _CacheEntry(stats);
      return stats;
    } catch (e) {
      debugPrint('Error getStudentStats: $e');
      return StudentDashboardStats.empty();
    }
  }

  /// Menghitung statistik pengelolaan untuk Guru/Admin
  Future<TeacherDashboardStats> getTeacherStats({
    required String classId,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _teacherCache.containsKey(classId)) {
      final entry = _teacherCache[classId]!;
      if (entry.isFresh(_defaultTtl)) {
        return entry.data;
      }
    }

    try {
      final results = await Future.wait([
        _meetingRepository.getMeetingsByClass(classId, isStaff: true),
        _classRepository.getClassMembers(classId),
        _assignmentRepository.getAssignmentsByClass(classId),
        _classRepository.getClass(classId).catchError((_) => null),
      ]);

      final meetings = results[0] as List<Meeting>;
      final membersRaw = results[1] as List<dynamic>;
      final assignments = results[2] as List<dynamic>;
      final classroom = results[3] as Classroom?;
      final teacherUid = classroom?.teacherId.trim();

      final activeMeetingsList = meetings
          .where((m) => m.status != ContentStatus.archived)
          .toList();

      final activeStudents = membersRaw.where((m) {
        if (m is ClassMember) {
          final isDosen = m.accountType == AccountType.dosen;
          final isOwner = teacherUid != null && teacherUid.isNotEmpty && m.uid == teacherUid;
          return m.status == MemberStatus.active && !isDosen && !isOwner;
        } else if (m is Map<String, dynamic>) {
          final status = (m['status'] as String? ?? '').toLowerCase();
          final role = (m['role'] as String? ?? m['accountType'] as String? ?? '').toUpperCase();
          final uid = (m['uid'] as String? ?? '').trim();
          final isDosen = role == 'GURU' || role == 'ADMIN' || role == 'DOSEN';
          final isOwner = teacherUid != null && teacherUid.isNotEmpty && uid == teacherUid;
          return status == 'active' && !isDosen && !isOwner;
        }
        return false;
      }).length;

      int totalEvals = 0;
      for (final m in activeMeetingsList) {
        if (m.pretestId != null && m.pretestId!.trim().isNotEmpty) totalEvals++;
        if (m.posttestId != null && m.posttestId!.trim().isNotEmpty) totalEvals++;
      }

      final stats = TeacherDashboardStats(
        activeMeetingsCount: activeMeetingsList.length,
        activeStudentsCount: activeStudents,
        totalEvaluationsCount: totalEvals,
        totalAssignmentsCount: assignments.length,
      );

      _teacherCache[classId] = _CacheEntry(stats);
      return stats;
    } catch (e) {
      debugPrint('Error getTeacherStats: $e');
      return TeacherDashboardStats.empty();
    }
  }

  /// Mengambil maksimal 3 deadline terdekat untuk kelas aktif
  /// - Siswa: Hanya menampilkan tugas/kuis yang BELUM dikerjakan
  /// - Guru: Menampilkan jadwal batas waktu pengumpulan tugas/kuis
  Future<List<DashboardDeadlineItem>> getUpcomingDeadlines({
    required String classId,
    required String uid,
    required bool isStaff,
  }) async {
    final now = DateTime.now();
    final List<DashboardDeadlineItem> items = [];

    try {
      // 1. Ambil tugas (assignments)
      final assignments = await _assignmentRepository.getAssignmentsByClass(classId);
      final activeAssignments = assignments.where((a) => a.deadline.isAfter(now)).toList();

      for (final a in activeAssignments) {
        if (!isStaff && uid.isNotEmpty) {
          final sub = await _assignmentRepository.getSubmission(
            classId: classId,
            assignmentId: a.id,
            submissionId: uid,
          );
          if (sub != null && sub.fileUrl.isNotEmpty) continue;
        }

        items.add(DashboardDeadlineItem(
          id: a.id,
          title: a.title,
          type: DeadlineType.assignment,
          deadline: a.deadline,
          classId: classId,
          meetingId: a.meetingId,
        ));
      }

      // 2. Ambil pertemuan untuk memetakan kuis
      final meetings = await _meetingRepository.getMeetingsByClass(classId, isStaff: isStaff);
      final publishedMeetings = meetings
          .where((m) => m.status == ContentStatus.published || m.status == ContentStatus.scheduled)
          .toList();

      final pretestToMeeting = <String, String>{};
      final posttestToMeeting = <String, String>{};

      for (final m in publishedMeetings) {
        if (m.pretestId != null && m.pretestId!.isNotEmpty) {
          pretestToMeeting[m.pretestId!] = m.id;
        }
        if (m.posttestId != null && m.posttestId!.isNotEmpty) {
          posttestToMeeting[m.posttestId!] = m.id;
        }
      }

      // 3. Ambil skor siswa jika role mahasiswa untuk filter tes yang sudah selesai
      Map<String, double> studentScores = {};
      if (!isStaff && uid.isNotEmpty) {
        studentScores = await _classRepository.getStudentScores(classId: classId, uid: uid);
      }

      // 4. Query pretests via Firestore batch query
      final firestore = _firestore;
      if (firestore != null && pretestToMeeting.isNotEmpty) {
        try {
          final pretestSnap = await firestore
              .collection('pretests')
              .where('class_id', isEqualTo: classId)
              .get();

          for (final doc in pretestSnap.docs) {
            final testId = doc.id;
            if (!pretestToMeeting.containsKey(testId)) continue;
            if (!isStaff && studentScores.containsKey('pre_$testId')) continue;

            final data = doc.data();
            final deadlineRaw = data['deadline'];
            DateTime? deadline;
            if (deadlineRaw is Timestamp) {
              deadline = deadlineRaw.toDate();
            } else if (deadlineRaw is String) {
              deadline = DateTime.tryParse(deadlineRaw);
            }

            if (deadline != null && deadline.isAfter(now)) {
              items.add(DashboardDeadlineItem(
                id: testId,
                title: data['title'] as String? ?? 'Pretest Pembelajaran',
                type: DeadlineType.pretest,
                deadline: deadline,
                classId: classId,
                meetingId: pretestToMeeting[testId],
              ));
            }
          }
        } catch (e) {
          debugPrint('Catatan baca deadline pretest: $e');
        }
      }

      // 5. Query posttests via Firestore batch query
      if (firestore != null && posttestToMeeting.isNotEmpty) {
        try {
          final posttestSnap = await firestore
              .collection('posttests')
              .where('class_id', isEqualTo: classId)
              .get();

          for (final doc in posttestSnap.docs) {
            final testId = doc.id;
            if (!posttestToMeeting.containsKey(testId)) continue;
            if (!isStaff && studentScores.containsKey('post_$testId')) continue;

            final data = doc.data();
            final deadlineRaw = data['deadline'];
            DateTime? deadline;
            if (deadlineRaw is Timestamp) {
              deadline = deadlineRaw.toDate();
            } else if (deadlineRaw is String) {
              deadline = DateTime.tryParse(deadlineRaw);
            }

            if (deadline != null && deadline.isAfter(now)) {
              items.add(DashboardDeadlineItem(
                id: testId,
                title: data['title'] as String? ?? 'Post Test Evaluasi',
                type: DeadlineType.posttest,
                deadline: deadline,
                classId: classId,
                meetingId: posttestToMeeting[testId],
              ));
            }
          }
        } catch (e) {
          debugPrint('Catatan baca deadline posttest: $e');
        }
      }

      // 6. Urutkan ASC berdasarkan deadline paling dekat
      items.sort((a, b) => a.deadline.compareTo(b.deadline));
      return items.take(3).toList();
    } catch (e) {
      debugPrint('Error getUpcomingDeadlines: $e');
      return [];
    }
  }
}
