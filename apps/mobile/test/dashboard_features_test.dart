import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/assignment.dart';
import 'package:mobile/models/class_member.dart';
import 'package:mobile/models/classroom.dart';
import 'package:mobile/models/content_status.dart';
import 'package:mobile/models/meeting.dart';
import 'package:mobile/presentation/main/widgets/highlight_features_grid.dart';
import 'package:mobile/presentation/main/widgets/learning_progress_card.dart';
import 'package:mobile/presentation/main/widgets/upcoming_deadline_card.dart';
import 'package:mobile/repositories/assignment_repository.dart';
import 'package:mobile/repositories/class_repository.dart';
import 'package:mobile/repositories/meeting_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:mobile/services/class_provider.dart';
import 'package:mobile/services/dashboard_stats_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_pipeline_test.dart';

class _FakeClassRepo extends ClassRepository {
  final Map<String, List<Classroom>> data;
  final Classroom? singleClass;
  final List<ClassMember> members;
  final bool throwOnGetClass;

  _FakeClassRepo(
    this.data, {
    this.singleClass,
    this.members = const [],
    this.throwOnGetClass = false,
  });

  @override
  Future<Map<String, List<Classroom>>> getMyClasses() async => data;

  @override
  Future<Classroom?> getClass(String classId) async {
    if (throwOnGetClass) throw Exception('Failed to load class');
    return singleClass;
  }

  @override
  Future<List<ClassMember>> getClassMembers(String classId) async => members;
}

class _FakeMeetingRepo extends MeetingRepository {
  final List<Meeting> meetings;
  _FakeMeetingRepo(this.meetings);

  @override
  Future<List<Meeting>> getMeetingsByClass(String classId, {bool isStaff = false}) async {
    return meetings;
  }
}

class _FakeAssignmentRepo extends AssignmentRepository {
  final List<Assignment> assignments;
  _FakeAssignmentRepo(this.assignments);

  @override
  Future<List<Assignment>> getAssignmentsByClass(String classId) async {
    return assignments;
  }
}

class _MockDashboardStatsService extends DashboardStatsService {
  final StudentDashboardStats? studentStatsToReturn;
  final TeacherDashboardStats? teacherStatsToReturn;
  final List<DashboardDeadlineItem> deadlinesToReturn;

  _MockDashboardStatsService({
    this.studentStatsToReturn,
    this.teacherStatsToReturn,
    this.deadlinesToReturn = const [],
  });

  @override
  Future<StudentDashboardStats> getStudentStats({
    required String classId,
    required String uid,
    bool forceRefresh = false,
  }) async {
    return studentStatsToReturn ?? StudentDashboardStats.empty();
  }

  @override
  Future<TeacherDashboardStats> getTeacherStats({
    required String classId,
    bool forceRefresh = false,
  }) async {
    return teacherStatsToReturn ?? TeacherDashboardStats.empty();
  }

  @override
  Future<List<DashboardDeadlineItem>> getUpcomingDeadlines({
    required String classId,
    required String uid,
    required bool isStaff,
  }) async {
    return deadlinesToReturn;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DashboardStatsService.clearCache();
  });

  group('Fase 3: LearningProgressCard Tests', () {
    testWidgets('1. Mahasiswa melihat kartu progres belajar dengan persentase dan rincian modul', (tester) async {
      final fakeUser = FakeUser(uid: 'student_1', email: 'student@farlean.edu');
      final mockAuth = MockAuthService(mockCurrentUser: fakeUser);
      final authProvider = AuthProvider(authService: mockAuth);

      const activeClass = Classroom(
        id: 'c_prog',
        name: 'Pemrograman Berorientasi Objek',
        teacherId: 'teacher_1',
        membershipStatus: 'active',
      );
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': [activeClass]}));
      await classProvider.loadClasses();

      final mockService = _MockDashboardStatsService(
        studentStatsToReturn: const StudentDashboardStats(
          progress: 0.75,
          completedActivities: 3,
          totalActivities: 4,
          completedMaterials: 2,
          totalMaterials: 2,
          completedQuizzes: 1,
          totalQuizzes: 1,
          completedAssignments: 0,
          totalAssignments: 1,
          averageScore: 92.5,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: LearningProgressCard(statsService: mockService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Progres Pembelajaran'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('2/2'), findsOneWidget); // Materi
      expect(find.text('1/1'), findsOneWidget); // Kuis
      expect(find.text('0/1'), findsOneWidget); // Tugas
      expect(find.text('92.5'), findsOneWidget); // Rata-rata
    });

    testWidgets('2. Dosen/Guru melihat Ringkasan Pengelolaan Kelas (bukan progres mahasiswa)', (tester) async {
      final fakeUser = FakeUser(uid: 'teacher_1', email: 'teacher@farlean.edu');
      final mockAuth = MockAuthService(
        mockCurrentUser: fakeUser,
        mockProfileToReturn: const AppUser(
          uid: 'teacher_1',
          name: 'Dosen Pembina',
          email: 'teacher@farlean.edu',
          accountType: AccountType.dosen,
          role: UserRole.guru,
          claimsRole: UserRole.guru,
        ),
      );
      final authProvider = AuthProvider(authService: mockAuth);

      const ownedClass = Classroom(
        id: 'c_owned',
        name: 'Rekayasa Perangkat Lunak',
        teacherId: 'teacher_1',
      );
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [ownedClass], 'joined': []}));
      await classProvider.loadClasses();

      final mockService = _MockDashboardStatsService(
        teacherStatsToReturn: const TeacherDashboardStats(
          activeMeetingsCount: 8,
          activeStudentsCount: 32,
          totalEvaluationsCount: 16,
          totalAssignmentsCount: 4,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: LearningProgressCard(statsService: mockService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan Kelas'), findsOneWidget);
      expect(find.text('Pengajar'), findsOneWidget);
      expect(find.text('8'), findsOneWidget); // Pertemuan
      expect(find.text('32'), findsOneWidget); // Mahasiswa
      expect(find.text('16'), findsOneWidget); // Evaluasi
      expect(find.text('4'), findsOneWidget); // Tugas
      // Memastikan string progres mahasiswa tidak tampil
      expect(find.text('Progres Pembelajaran'), findsNothing);
    });
  });

  group('Fase 4: UpcomingDeadlineCard Tests', () {
    testWidgets('1. Menampilkan empty state ramah saat tidak ada deadline', (tester) async {
      final fakeUser = FakeUser(uid: 'user_1', email: 'user@farlean.edu');
      final authProvider = AuthProvider(authService: MockAuthService(mockCurrentUser: fakeUser));

      const activeClass = Classroom(
        id: 'c_deadlines',
        name: 'Jaringan Komputer',
        teacherId: 'teacher_1',
        membershipStatus: 'active',
      );
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': [activeClass]}));
      await classProvider.loadClasses();

      final mockService = _MockDashboardStatsService(deadlinesToReturn: []);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: UpcomingDeadlineCard(statsService: mockService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Terkendali'), findsOneWidget);
      expect(find.text('Semua tugas dan evaluasi terkendali. Belum ada tenggat waktu terdekat.'), findsOneWidget);
    });

    testWidgets('2. Menampilkan item deadline terdekat dengan badge waktu dan tipe', (tester) async {
      final fakeUser = FakeUser(uid: 'user_1', email: 'user@farlean.edu');
      final authProvider = AuthProvider(authService: MockAuthService(mockCurrentUser: fakeUser));

      const activeClass = Classroom(
        id: 'c_deadlines',
        name: 'Jaringan Komputer',
        teacherId: 'teacher_1',
        membershipStatus: 'active',
      );
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': [activeClass]}));
      await classProvider.loadClasses();

      final tomorrow = DateTime.now().add(const Duration(hours: 12));
      final nextWeek = DateTime.now().add(const Duration(days: 5));

      final mockService = _MockDashboardStatsService(
        deadlinesToReturn: [
          DashboardDeadlineItem(
            id: 'ass_1',
            title: 'Tugas Analisis Paket Wireshark',
            type: DeadlineType.assignment,
            deadline: tomorrow,
            classId: 'c_deadlines',
          ),
          DashboardDeadlineItem(
            id: 'post_1',
            title: 'Post Test Subnetting IPv4',
            type: DeadlineType.posttest,
            deadline: nextWeek,
            classId: 'c_deadlines',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: UpcomingDeadlineCard(statsService: mockService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tenggat Waktu Terdekat'), findsOneWidget);
      expect(find.text('2 Mendatang'), findsOneWidget);
      expect(find.text('Tugas Analisis Paket Wireshark'), findsOneWidget);
      expect(find.text('Post Test Subnetting IPv4'), findsOneWidget);
      expect(find.text('Tugas'), findsOneWidget);
      expect(find.text('Posttest'), findsOneWidget);
    });
  });

  group('Fase 5: HighlightFeaturesGrid Tests', () {
    testWidgets('1. Grid merender 6 fitur sorotan lengkap', (tester) async {
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': []}));
      await classProvider.loadClasses();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChangeNotifierProvider<ClassProvider>.value(
              value: classProvider,
              child: const HighlightFeaturesGrid(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fitur Sorotan'), findsOneWidget);
      expect(find.text('Pretest'), findsOneWidget);
      expect(find.text('Materi'), findsOneWidget);
      expect(find.text('Video'), findsOneWidget);
      expect(find.text('Tugas'), findsOneWidget);
      expect(find.text('Posttest'), findsOneWidget);
      expect(find.text('Diskusi'), findsOneWidget);
    });

    testWidgets('2. Fitur pembelajaran terikat kelas menampilkan snackbar jika belum memilih kelas', (tester) async {
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': []}));
      await classProvider.loadClasses();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChangeNotifierProvider<ClassProvider>.value(
              value: classProvider,
              child: const HighlightFeaturesGrid(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ketuk Pretest saat tidak ada kelas
      await tester.tap(find.text('Pretest'));
      await tester.pumpAndSettle();

      expect(find.text('Silakan bergabung atau pilih kelas aktif terlebih dahulu untuk mengakses fitur pembelajaran ini.'), findsOneWidget);
    });
  });

  group('Fase 6: DashboardStatsService.getTeacherStats Unit Tests', () {
    test('Counts non-archived meetings, active students excluding owner & dosen, evaluations, and assignments', () async {
      const classId = 'c_teacher_stats_1';
      final fakeMeetings = [
        const Meeting(
          id: 'm1',
          classId: classId,
          number: 1,
          title: 'Published Meeting',
          status: ContentStatus.published,
          pretestId: 'pre_1',
          posttestId: 'post_1',
        ),
        const Meeting(
          id: 'm2',
          classId: classId,
          number: 2,
          title: 'Scheduled Meeting',
          status: ContentStatus.scheduled,
          pretestId: 'pre_2',
          posttestId: '   ',
        ),
        const Meeting(
          id: 'm3',
          classId: classId,
          number: 3,
          title: 'Draft Meeting',
          status: ContentStatus.draft,
          pretestId: '',
          posttestId: 'post_3',
        ),
        const Meeting(
          id: 'm4',
          classId: classId,
          number: 4,
          title: 'Archived Meeting',
          status: ContentStatus.archived,
          pretestId: 'pre_archived',
          posttestId: 'post_archived',
        ),
      ];

      final fakeMembers = [
        // Owner present in members list (should be excluded even if accountType is mahasiswa)
        const ClassMember(
          uid: 'owner_uid',
          displayName: 'Pemilik Kelas',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.active,
        ),
        // Another lecturer (AccountType.dosen, active) -> excluded
        const ClassMember(
          uid: 'co_dosen',
          displayName: 'Co-Dosen',
          accountType: AccountType.dosen,
          status: MemberStatus.active,
        ),
        // Active student 1 -> counted
        const ClassMember(
          uid: 'student_1',
          displayName: 'Budi',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.active,
        ),
        // Active student 2 -> counted
        const ClassMember(
          uid: 'student_2',
          displayName: 'Siti',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.active,
        ),
        // Pending student -> excluded
        const ClassMember(
          uid: 'student_pending',
          displayName: 'Andi',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.pending,
        ),
        // Removed student -> excluded
        const ClassMember(
          uid: 'student_removed',
          displayName: 'Deni',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.removed,
        ),
      ];

      final fakeAssignments = [
        Assignment(
          id: 'a1',
          classId: classId,
          title: 'Tugas 1',
          deadline: DateTime(2026, 12, 1),
        ),
        Assignment(
          id: 'a2',
          classId: classId,
          title: 'Tugas 2',
          deadline: DateTime(2026, 12, 8),
        ),
      ];

      final service = DashboardStatsService(
        meetingRepository: _FakeMeetingRepo(fakeMeetings),
        classRepository: _FakeClassRepo(
          const {'owned': [], 'joined': []},
          singleClass: const Classroom(
            id: classId,
            name: 'Sistem Terdistribusi',
            teacherId: 'owner_uid',
          ),
          members: fakeMembers,
        ),
        assignmentRepository: _FakeAssignmentRepo(fakeAssignments),
      );

      final stats = await service.getTeacherStats(classId: classId, forceRefresh: true);

      expect(stats.activeMeetingsCount, equals(3)); // m1, m2, m3 (m4 archived excluded)
      expect(stats.activeStudentsCount, equals(2)); // student_1, student_2
      expect(stats.totalEvaluationsCount, equals(4)); // pre_1, post_1, pre_2, post_3
      expect(stats.totalAssignmentsCount, equals(2)); // a1, a2
    });

    test('Falls back gracefully when getClass throws while still filtering dosen and non-active members', () async {
      const classId = 'c_teacher_stats_fallback';
      final service = DashboardStatsService(
        meetingRepository: _FakeMeetingRepo(const [
          Meeting(
            id: 'm1',
            classId: classId,
            number: 1,
            title: 'Pertemuan 1',
            status: ContentStatus.published,
            pretestId: 'pre_1',
          ),
        ]),
        classRepository: _FakeClassRepo(
          const {'owned': [], 'joined': []},
          throwOnGetClass: true,
          members: const [
            ClassMember(
              uid: 'dosen_1',
              displayName: 'Dosen',
              accountType: AccountType.dosen,
              status: MemberStatus.active,
            ),
            ClassMember(
              uid: 'student_1',
              displayName: 'Mahasiswa 1',
              accountType: AccountType.mahasiswa,
              status: MemberStatus.active,
            ),
          ],
        ),
        assignmentRepository: _FakeAssignmentRepo(const []),
      );

      final stats = await service.getTeacherStats(classId: classId, forceRefresh: true);
      expect(stats.activeMeetingsCount, equals(1));
      expect(stats.activeStudentsCount, equals(1));
      expect(stats.totalEvaluationsCount, equals(1));
      expect(stats.totalAssignmentsCount, equals(0));
    });
  });

  group('Fase 7: Class-Switch Race Condition & EN Localization Tests', () {
    testWidgets('LearningProgressCard discards stale response when switching classes mid-flight', (tester) async {
      final fakeUser = FakeUser(uid: 'teacher_race', email: 'teacher@farlean.edu');
      final authProvider = AuthProvider(
        authService: MockAuthService(
          mockCurrentUser: fakeUser,
          mockProfileToReturn: const AppUser(
            uid: 'teacher_race',
            name: 'Dosen Race',
            email: 'teacher@farlean.edu',
            accountType: AccountType.dosen,
            role: UserRole.guru,
            claimsRole: UserRole.guru,
          ),
        ),
      );

      const classA = Classroom(id: 'c_slow', name: 'Kelas Lambat', teacherId: 'teacher_race');
      const classB = Classroom(id: 'c_fast', name: 'Kelas Cepat', teacherId: 'teacher_race');

      final classProvider = ClassProvider(
        classRepository: _FakeClassRepo({'owned': [classA, classB], 'joined': []}),
      );
      await classProvider.loadClasses();
      await classProvider.selectClass('c_slow');

      final slowCompleter = Completer<TeacherDashboardStats>();
      final fastCompleter = Completer<TeacherDashboardStats>();
      final raceService = _CompletableStatsService(
        teacherCompleters: {
          'c_slow': slowCompleter,
          'c_fast': fastCompleter,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: LearningProgressCard(statsService: raceService),
            ),
          ),
        ),
      );
      await tester.pump();

      // Switch to c_fast while c_slow is still loading
      await classProvider.selectClass('c_fast');
      await tester.pump();
      await tester.pump();

      // Complete c_fast first
      fastCompleter.complete(const TeacherDashboardStats(
        activeMeetingsCount: 7,
        activeStudentsCount: 25,
        totalEvaluationsCount: 10,
        totalAssignmentsCount: 3,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Course Overview'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);

      // Now complete stale c_slow with different numbers -> must be ignored!
      slowCompleter.complete(const TeacherDashboardStats(
        activeMeetingsCount: 99,
        activeStudentsCount: 88,
        totalEvaluationsCount: 77,
        totalAssignmentsCount: 66,
      ));
      await tester.pumpAndSettle();

      expect(find.text('7'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('99'), findsNothing);
      expect(find.text('88'), findsNothing);
    });

    testWidgets('UpcomingDeadlineCard discards stale response when switching classes mid-flight and renders EN strings', (tester) async {
      final fakeUser = FakeUser(uid: 'student_race', email: 'student@farlean.edu');
      final authProvider = AuthProvider(
        authService: MockAuthService(mockCurrentUser: fakeUser),
      );

      const classA = Classroom(
        id: 'c_slow',
        name: 'Kelas Lambat',
        teacherId: 't1',
        membershipStatus: 'active',
      );
      const classB = Classroom(
        id: 'c_fast',
        name: 'Kelas Cepat',
        teacherId: 't2',
        membershipStatus: 'active',
      );

      final classProvider = ClassProvider(
        classRepository: _FakeClassRepo({'owned': [], 'joined': [classA, classB]}),
      );
      await classProvider.loadClasses();
      await classProvider.selectClass('c_slow');

      final slowCompleter = Completer<List<DashboardDeadlineItem>>();
      final fastCompleter = Completer<List<DashboardDeadlineItem>>();
      final raceService = _CompletableStatsService(
        deadlineCompleters: {
          'c_slow': slowCompleter,
          'c_fast': fastCompleter,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
                ChangeNotifierProvider<ClassProvider>.value(value: classProvider),
              ],
              child: UpcomingDeadlineCard(statsService: raceService),
            ),
          ),
        ),
      );
      await tester.pump();

      // Switch to c_fast while c_slow is still loading
      await classProvider.selectClass('c_fast');
      await tester.pump();
      await tester.pump();

      fastCompleter.complete([
        DashboardDeadlineItem(
          id: 'fast_ass',
          title: 'Fast Class Assignment',
          type: DeadlineType.assignment,
          deadline: DateTime.now().add(const Duration(days: 2)),
          classId: 'c_fast',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Upcoming Deadlines'), findsOneWidget);
      expect(find.text('1 Upcoming'), findsOneWidget);
      expect(find.text('Assignment'), findsOneWidget);
      expect(find.text('Fast Class Assignment'), findsOneWidget);

      // Complete stale c_slow -> must be ignored
      slowCompleter.complete([
        DashboardDeadlineItem(
          id: 'slow_pre',
          title: 'Stale Slow Pretest',
          type: DeadlineType.pretest,
          deadline: DateTime.now().add(const Duration(days: 1)),
          classId: 'c_slow',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Fast Class Assignment'), findsOneWidget);
      expect(find.text('Stale Slow Pretest'), findsNothing);
    });

    testWidgets('HighlightFeaturesGrid renders localized EN titles and subtitles', (tester) async {
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': []}));
      await classProvider.loadClasses();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChangeNotifierProvider<ClassProvider>.value(
              value: classProvider,
              child: const HighlightFeaturesGrid(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Featured Learning'), findsOneWidget);
      expect(find.text('Pretest'), findsOneWidget);
      expect(find.text('Materials'), findsOneWidget);
      expect(find.text('Videos'), findsOneWidget);
      expect(find.text('Assignments'), findsOneWidget);
      expect(find.text('Posttest'), findsOneWidget);
      expect(find.text('Discussion'), findsOneWidget);
    });
  });
}

class _CompletableStatsService extends DashboardStatsService {
  final Map<String, Completer<TeacherDashboardStats>> teacherCompleters;
  final Map<String, Completer<List<DashboardDeadlineItem>>> deadlineCompleters;

  _CompletableStatsService({
    this.teacherCompleters = const {},
    this.deadlineCompleters = const {},
  });

  @override
  Future<TeacherDashboardStats> getTeacherStats({
    required String classId,
    bool forceRefresh = false,
  }) {
    return teacherCompleters[classId]?.future ?? Future.value(TeacherDashboardStats.empty());
  }

  @override
  Future<List<DashboardDeadlineItem>> getUpcomingDeadlines({
    required String classId,
    required String uid,
    required bool isStaff,
  }) {
    return deadlineCompleters[classId]?.future ?? Future.value([]);
  }
}
