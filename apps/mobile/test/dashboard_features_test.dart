import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/classroom.dart';
import 'package:mobile/presentation/main/widgets/highlight_features_grid.dart';
import 'package:mobile/presentation/main/widgets/learning_progress_card.dart';
import 'package:mobile/presentation/main/widgets/upcoming_deadline_card.dart';
import 'package:mobile/repositories/class_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:mobile/services/class_provider.dart';
import 'package:mobile/services/dashboard_stats_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_pipeline_test.dart';

class _FakeClassRepo extends ClassRepository {
  final Map<String, List<Classroom>> data;
  _FakeClassRepo(this.data);

  @override
  Future<Map<String, List<Classroom>>> getMyClasses() async => data;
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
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
      expect(find.text('Diskusi'), findsOneWidget);
      expect(find.text('Posttest'), findsOneWidget);
      expect(find.text('Buku Panduan'), findsOneWidget);
    });

    testWidgets('2. Fitur pembelajaran terikat kelas menampilkan snackbar jika belum memilih kelas', (tester) async {
      final classProvider = ClassProvider(classRepository: _FakeClassRepo({'owned': [], 'joined': []}));
      await classProvider.loadClasses();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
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
}
