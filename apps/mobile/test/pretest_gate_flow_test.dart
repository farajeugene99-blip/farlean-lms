import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/content_status.dart';
import 'package:mobile/models/material_content.dart';
import 'package:mobile/models/meeting.dart';
import 'package:mobile/models/posttest.dart';
import 'package:mobile/models/pretest.dart';
import 'package:mobile/models/question.dart';
import 'package:mobile/models/test_attempt.dart';
import 'package:mobile/presentation/common/error_view.dart';
import 'package:mobile/presentation/posttest/posttest_screen.dart';
import 'package:mobile/presentation/pretest/pretest_screen.dart';
import 'package:mobile/repositories/attempt_repository.dart';
import 'package:mobile/repositories/material_repository.dart';
import 'package:mobile/repositories/meeting_repository.dart';
import 'package:mobile/repositories/posttest_repository.dart';
import 'package:mobile/repositories/pretest_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:provider/provider.dart';

import 'session_pipeline_test.dart';

class MockPretestRepoForGate extends PretestRepository {
  final Pretest mockPretest;
  final List<Question> mockQuestions;

  MockPretestRepoForGate({
    required this.mockPretest,
    this.mockQuestions = const [],
  });

  @override
  Future<Pretest?> getPretest(String pretestId) async => mockPretest;

  @override
  Future<List<Question>> getQuestions(String pretestId) async => mockQuestions;
}

class MockPosttestRepoForGate extends PosttestRepository {
  final Posttest mockPosttest;
  final List<Question> mockQuestions;

  MockPosttestRepoForGate({
    required this.mockPosttest,
    this.mockQuestions = const [],
  });

  @override
  Future<Posttest?> getPosttest(String posttestId) async => mockPosttest;

  @override
  Future<List<Question>> getQuestions(String posttestId) async => mockQuestions;
}

class MockMeetingRepoForGate extends MeetingRepository {
  final Meeting? mockMeeting;

  MockMeetingRepoForGate({this.mockMeeting});

  @override
  Future<Meeting?> getMeeting(String meetingId) async => mockMeeting;
}

class MockAttemptRepoForGate extends AttemptRepository {
  final TestAttempt? mockInProgressAttempt;
  int startAttemptCalls = 0;

  MockAttemptRepoForGate({this.mockInProgressAttempt});

  @override
  Future<TestAttempt?> getInProgressAttempt({
    required String userId,
    required String testId,
  }) async => mockInProgressAttempt;

  @override
  Future<int> getAttemptCount({
    required String userId,
    required String testId,
  }) async => 0;

  @override
  Future<TestAttempt> startAttempt({
    required String userId,
    required String testId,
    required String classId,
    required int attemptNo,
    required List<String> questionOrder,
    String kind = 'pretest',
  }) async {
    startAttemptCalls++;
    return TestAttempt(
      id: 'att_01',
      userId: userId,
      testId: testId,
      classId: classId,
      attemptNo: attemptNo,
      answers: const {},
      questionOrder: questionOrder,
      score: null,
      status: AttemptStatus.inProgress,
      startedAt: DateTime.now(),
      kind: kind,
    );
  }
}

class MockMaterialRepoForGate extends MaterialRepository {
  final bool Function() hasOpenedCallback;
  final MaterialContent? mockMaterial;

  MockMaterialRepoForGate({
    required this.hasOpenedCallback,
    this.mockMaterial,
  });

  @override
  Future<bool> hasOpenedMateri({
    required String classId,
    required String meetingId,
    required String uid,
  }) async {
    return hasOpenedCallback();
  }

  @override
  Future<MaterialContent?> getMaterial(String materiId) async {
    return mockMaterial;
  }
}

void main() {
  group('Pedagogical Gate & Evaluation Flow Tests', () {
    late Pretest testPretest;
    late Posttest testPosttest;
    late AuthProvider authProvider;

    setUp(() {
      testPretest = const Pretest(
        id: 'test_pre_01',
        classId: 'class_01',
        meetingId: 'meet_01',
        title: 'Pretest Algoritma',
        duration: 15,
        maxAttempts: 2,
        status: ContentStatus.published,
      );

      testPosttest = const Posttest(
        id: 'test_post_01',
        classId: 'class_01',
        meetingId: 'meet_01',
        title: 'Post Test Algoritma',
        duration: 15,
        maxAttempts: 1,
        status: ContentStatus.published,
      );

      final fakeUser = FakeUser(uid: 'student_01', email: 'budi@farlean.edu');
      final mockAuthService = MockAuthService(
        mockCurrentUser: fakeUser,
        mockProfileToReturn: AppUser(
          uid: 'student_01',
          name: 'Budi Mahasiswa',
          email: 'budi@farlean.edu',
          accountType: AccountType.mahasiswa,
          role: UserRole.user,
        ),
      );
      authProvider = AuthProvider(authService: mockAuthService);
    });

    Widget createPretestWidget({
      required MaterialRepository materialRepo,
      required PretestRepository pretestRepo,
      AttemptRepository? attemptRepo,
      DateTime Function()? nowProvider,
    }) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChangeNotifierProvider<AuthProvider>.value(
          value: authProvider,
          child: PretestScreen(
            pretestId: 'test_pre_01',
            classId: 'class_01',
            meetingId: 'meet_01',
            pretestRepository: pretestRepo,
            materialRepository: materialRepo,
            attemptRepository: attemptRepo ?? MockAttemptRepoForGate(),
            nowProvider: nowProvider,
          ),
        ),
      );
    }

    Widget createPosttestWidget({
      required PosttestRepository posttestRepo,
      required MaterialRepository materialRepo,
      required MeetingRepository meetingRepo,
      AttemptRepository? attemptRepo,
      DateTime Function()? nowProvider,
    }) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChangeNotifierProvider<AuthProvider>.value(
          value: authProvider,
          child: PosttestScreen(
            posttestId: 'test_post_01',
            classId: 'class_01',
            meetingId: 'meet_01',
            posttestRepository: posttestRepo,
            materialRepository: materialRepo,
            meetingRepository: meetingRepo,
            attemptRepository: attemptRepo ?? MockAttemptRepoForGate(),
            nowProvider: nowProvider,
          ),
        ),
      );
    }

    // =========================================================================
    // 1. PRETEST TESTS (Evaluasi Awal Tanpa Gate Materi)
    // =========================================================================
    testWidgets('1. Pretest dapat langsung dikerjakan meskipun materi belum pernah dibuka', (tester) async {
      final materialRepo = MockMaterialRepoForGate(hasOpenedCallback: () => false);
      final pretestRepo = MockPretestRepoForGate(
        mockPretest: testPretest,
        mockQuestions: const [
          Question(
            id: 'q1',
            text: 'Apa kompleksitas Quicksort best case?',
            options: ['O(n)', 'O(n log n)', 'O(n^2)', 'O(1)', 'O(log n)'],
          ),
        ],
      );

      await tester.pumpWidget(createPretestWidget(
        materialRepo: materialRepo,
        pretestRepo: pretestRepo,
      ));
      await tester.pumpAndSettle();

      // Memastikan gate screen materi tidak muncul pada pretest
      expect(find.text('Materi Belum Dibuka'), findsNothing);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.text('Apa kompleksitas Quicksort best case?'), findsOneWidget);
      expect(find.text('O(n log n)'), findsOneWidget);
    });

    testWidgets('2. Pretest menolak memulai kuis jika berstatus Draft (Client Gate)', (tester) async {
      final materialRepo = MockMaterialRepoForGate(hasOpenedCallback: () => true);
      final draftPretest = testPretest.copyWith(status: ContentStatus.draft);
      final pretestRepo = MockPretestRepoForGate(mockPretest: draftPretest);
      final attemptRepo = MockAttemptRepoForGate();

      await tester.pumpWidget(createPretestWidget(
        materialRepo: materialRepo,
        pretestRepo: pretestRepo,
        attemptRepo: attemptRepo,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.textContaining('masih berstatus Draft dan belum dibuka'), findsOneWidget);
      expect(attemptRepo.startAttemptCalls, equals(0));
    });

    testWidgets('3. Pretest stale recovery dengan 0 jawaban menampilkan pesan sesi berakhir', (tester) async {
      final materialRepo = MockMaterialRepoForGate(hasOpenedCallback: () => true);
      final pretestRepo = MockPretestRepoForGate(
        mockPretest: testPretest,
        mockQuestions: const [
          Question(id: 'q1', text: 'Soal 1', options: ['A', 'B']),
        ],
      );
      final staleAttempt = TestAttempt(
        id: 'stale_att_01',
        userId: 'student_01',
        testId: 'test_pre_01',
        classId: 'class_01',
        attemptNo: 1,
        answers: const {},
        questionOrder: const ['q1'],
        status: AttemptStatus.inProgress,
        startedAt: DateTime.now().subtract(const Duration(hours: 2)),
      );
      final attemptRepo = MockAttemptRepoForGate(mockInProgressAttempt: staleAttempt);

      await tester.pumpWidget(createPretestWidget(
        materialRepo: materialRepo,
        pretestRepo: pretestRepo,
        attemptRepo: attemptRepo,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.textContaining('Sesi pengerjaan sebelumnya telah berakhir sebelum jawaban dikumpulkan'), findsOneWidget);
    });

    // =========================================================================
    // 2. POSTTEST TESTS (Evaluasi Akhir dengan Prasyarat Materi & Bypass)
    // =========================================================================
    testWidgets('4. Posttest menampilkan Gate Screen jika materi ada dan belum dibuka oleh mahasiswa', (tester) async {
      const mockMat = MaterialContent(
        id: 'mat_01',
        meetingId: 'meet_01',
        classId: 'class_01',
        title: 'Materi Pengenalan Flutter',
        content: [],
        status: ContentStatus.published,
        updatedBy: 'tester',
      );
      const mockMeeting = Meeting(
        id: 'meet_01',
        classId: 'class_01',
        number: 1,
        title: 'Pertemuan 1',
        materiId: 'mat_01',
        posttestId: 'test_post_01',
      );

      final materialRepo = MockMaterialRepoForGate(
        hasOpenedCallback: () => false,
        mockMaterial: mockMat,
      );
      final posttestRepo = MockPosttestRepoForGate(
        mockPosttest: testPosttest,
        mockQuestions: const [
          Question(id: 'q1', text: 'Soal Posttest 1', options: ['A', 'B']),
        ],
      );
      final meetingRepo = MockMeetingRepoForGate(mockMeeting: mockMeeting);

      await tester.pumpWidget(createPosttestWidget(
        posttestRepo: posttestRepo,
        materialRepo: materialRepo,
        meetingRepo: meetingRepo,
      ));
      await tester.pumpAndSettle();

      // Gate harus muncul karena materi published tersedia tapi belum dibuka
      expect(find.text('Materi Belum Dibuka'), findsOneWidget);
      expect(find.text('Akses Post Test Terkunci'), findsOneWidget);
      expect(find.text('Buka Materi Pembelajaran'), findsOneWidget);
      expect(find.text('Soal Posttest 1'), findsNothing);
    });

    testWidgets('5. Posttest membypass gate jika dosen belum mengunggah materi pembelajaran (material == null)', (tester) async {
      const mockMeeting = Meeting(
        id: 'meet_01',
        classId: 'class_01',
        number: 1,
        title: 'Pertemuan 1',
        materiId: null, // Materi tidak diunggah/not available
        posttestId: 'test_post_01',
      );

      final materialRepo = MockMaterialRepoForGate(
        hasOpenedCallback: () => false,
        mockMaterial: null,
      );
      final posttestRepo = MockPosttestRepoForGate(
        mockPosttest: testPosttest,
        mockQuestions: const [
          Question(id: 'q1', text: 'Soal Posttest 1', options: ['A', 'B']),
        ],
      );
      final meetingRepo = MockMeetingRepoForGate(mockMeeting: mockMeeting);

      await tester.pumpWidget(createPosttestWidget(
        posttestRepo: posttestRepo,
        materialRepo: materialRepo,
        meetingRepo: meetingRepo,
      ));
      await tester.pumpAndSettle();

      // Mahasiswa langsung dapat mengerjakan posttest karena syarat materi dibypass
      expect(find.text('Materi Belum Dibuka'), findsNothing);
      expect(find.text('Soal Posttest 1'), findsOneWidget);
    });

    testWidgets('6. Posttest langsung membuka soal jika materi yang ada sudah pernah dibuka', (tester) async {
      const mockMat = MaterialContent(
        id: 'mat_01',
        meetingId: 'meet_01',
        classId: 'class_01',
        title: 'Materi Pengenalan Flutter',
        content: [],
        status: ContentStatus.published,
        updatedBy: 'tester',
      );
      const mockMeeting = Meeting(
        id: 'meet_01',
        classId: 'class_01',
        number: 1,
        title: 'Pertemuan 1',
        materiId: 'mat_01',
        posttestId: 'test_post_01',
      );

      final materialRepo = MockMaterialRepoForGate(
        hasOpenedCallback: () => true, // Sudah pernah dibuka
        mockMaterial: mockMat,
      );
      final posttestRepo = MockPosttestRepoForGate(
        mockPosttest: testPosttest,
        mockQuestions: const [
          Question(id: 'q1', text: 'Soal Posttest 1', options: ['A', 'B']),
        ],
      );
      final meetingRepo = MockMeetingRepoForGate(mockMeeting: mockMeeting);

      await tester.pumpWidget(createPosttestWidget(
        posttestRepo: posttestRepo,
        materialRepo: materialRepo,
        meetingRepo: meetingRepo,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Materi Belum Dibuka'), findsNothing);
      expect(find.text('Soal Posttest 1'), findsOneWidget);
    });
  });
}
