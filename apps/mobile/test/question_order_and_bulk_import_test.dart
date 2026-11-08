import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/content_status.dart';
import 'package:mobile/models/meeting.dart';
import 'package:mobile/models/pretest.dart';
import 'package:mobile/models/question.dart';
import 'package:mobile/presentation/meeting/meeting_detail_screen.dart';
import 'package:mobile/repositories/pretest_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:mobile/utils/question_bulk_parser.dart';
import 'package:provider/provider.dart';

import 'session_pipeline_test.dart';

AuthProvider _createStaffAuth() {
  final fakeUser = FakeUser(
    uid: 'guru_1',
    email: 'dosen@farlean.edu',
    mockClaims: const {'role': 'GURU'},
  );
  final mockAuth = MockAuthService(
    mockCurrentUser: fakeUser,
    mockProfileToReturn: const AppUser(
      uid: 'guru_1',
      name: 'Dosen Farlean',
      email: 'dosen@farlean.edu',
      accountType: AccountType.dosen,
      role: UserRole.guru,
      claimsRole: UserRole.guru,
    ),
  );
  return AuthProvider(authService: mockAuth);
}

class MockPretestRepoForOrderTest extends PretestRepository {
  final List<Question> initialQuestions;
  final ContentStatus status;
  Question? lastSavedQuestion;
  int? lastSavedOrderIndex;
  List<QuestionDraftItem>? lastBatchQuestions;
  int? lastStartOrderIndex;

  MockPretestRepoForOrderTest({
    required this.initialQuestions,
    this.status = ContentStatus.draft,
  });

  @override
  Future<Pretest?> getPretest(String testId) async {
    return Pretest(
      id: testId,
      classId: 'cls_1',
      meetingId: 'meet_1',
      title: 'Ujian Jaringan Komputer',
      status: status,
    );
  }

  @override
  Future<List<Question>> getQuestions(String testId) async {
    return List.from(initialQuestions);
  }

  @override
  Future<void> saveQuestionAndKey({
    required String testId,
    required Question question,
    required int correctOptionIndex,
    String? explanation,
    int? orderIndex,
  }) async {
    lastSavedQuestion = question;
    lastSavedOrderIndex = orderIndex;
  }

  @override
  Future<int> saveQuestionsBatch({
    required String testId,
    required List<QuestionDraftItem> questions,
    int startOrderIndex = 1,
  }) async {
    lastBatchQuestions = questions;
    lastStartOrderIndex = startOrderIndex;
    return questions.length;
  }
}

void main() {
  group('1. Question Model orderIndex & createdAt Tests', () {
    test('Question.fromMap parses order_index, createdAt timestamp and defaults properly', () {
      final now = DateTime(2026, 3, 15, 10, 30);
      final mapWithTimestamp = {
        'text': 'Apa protokol layer 3?',
        'type': 'multiple_choice',
        'options': ['IP', 'TCP'],
        'points': 10,
        'order_index': 5,
        'created_at': Timestamp.fromDate(now),
      };

      final q1 = Question.fromMap(mapWithTimestamp, id: 'q_01');
      expect(q1.id, equals('q_01'));
      expect(q1.orderIndex, equals(5));
      expect(q1.createdAt, equals(now));

      final q1Map = q1.toMap();
      expect(q1Map['order_index'], equals(5));
      expect(q1Map['created_at'], isA<Timestamp>());

      // Backward compatibility: missing order_index defaults to 0
      final legacyMap = {
        'text': 'Soal tanpa order index',
        'options': ['A', 'B'],
      };
      final qLegacy = Question.fromMap(legacyMap, id: 'q_legacy');
      expect(qLegacy.orderIndex, equals(0));
      expect(qLegacy.createdAt, isNull);
    });

    test('Question.copyWith creates updated copy preserving unspecified fields', () {
      final q = Question(
        id: 'q_old',
        text: 'Soal awal',
        options: const ['A', 'B'],
        orderIndex: 3,
      );

      final updated = q.copyWith(text: 'Soal baru', orderIndex: 4);
      expect(updated.id, equals('q_old'));
      expect(updated.text, equals('Soal baru'));
      expect(updated.options, equals(['A', 'B']));
      expect(updated.orderIndex, equals(4));
    });
  });

  group('2. Deterministic In-Memory Question Sorting Tests', () {
    test('Sorts by orderIndex asc first, then createdAt asc, then id asc', () {
      final t1 = DateTime(2026, 1, 1, 10, 0);
      final t2 = DateTime(2026, 1, 1, 11, 0);

      final qA = Question(id: 'q_z', text: 'Z', orderIndex: 2);
      final qB = Question(id: 'q_a', text: 'A', orderIndex: 1);
      final qC = Question(id: 'q_old_2', text: 'Old 2', orderIndex: 0, createdAt: t2);
      final qD = Question(id: 'q_old_1', text: 'Old 1', orderIndex: 0, createdAt: t1);
      final qE = Question(id: 'q_no_date_b', text: 'No Date B', orderIndex: 0);
      final qF = Question(id: 'q_no_date_a', text: 'No Date A', orderIndex: 0);

      final list = [qA, qC, qE, qB, qF, qD];

      list.sort((a, b) {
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

      expect(list.map((q) => q.id).toList(), equals([
        'q_a',          // orderIndex 1
        'q_z',          // orderIndex 2
        'q_old_1',      // orderIndex 0, createdAt t1
        'q_old_2',      // orderIndex 0, createdAt t2
        'q_no_date_a',  // orderIndex 0, no createdAt, id asc
        'q_no_date_b',  // orderIndex 0, no createdAt, id asc
      ]));
    });
  });

  group('3. PretestRepository Batch Import & Safeguards Tests', () {
    test('saveQuestionsBatch sends batch request and startOrderIndex', () async {
      late Map<String, dynamic> capturedBody;

      final mockClient = MockClient((request) async {
        capturedBody = jsonDecode(request.body);
        return http.Response(
          jsonEncode({
            'success': true,
            'count': 2,
            'qids': ['q1', 'q2'],
          }),
          200,
        );
      });

      final repo = PretestRepository(httpClient: mockClient);
      final drafts = [
        QuestionDraftItem(
          qid: 'draft_01',
          text: 'Soal 1',
          options: ['A', 'B'],
          correctOptionIndex: 0,
        ),
        QuestionDraftItem(
          qid: 'draft_02',
          text: 'Soal 2',
          options: ['X', 'Y'],
          correctOptionIndex: 1,
        ),
      ];

      final count = await repo.saveQuestionsBatch(
        testId: 'test_123',
        questions: drafts,
        startOrderIndex: 5,
      );

      expect(count, equals(2));
      expect(capturedBody['testId'], equals('test_123'));
      expect(capturedBody['startOrderIndex'], equals(5));
      expect(capturedBody['questions'].length, equals(2));
      expect(capturedBody['questions'][0]['qid'], equals('draft_01'));
      expect(capturedBody['questions'][1]['qid'], equals('draft_02'));
    });

    test('saveQuestionsBatch throws immediately on 401, 403, 429 WITHOUT sequential fallback', () async {
      int requestCount = 0;

      final mockClient = MockClient((request) async {
        requestCount++;
        return http.Response(
          jsonEncode({'error': 'Rate limit exceeded. Coba lagi dalam beberapa saat.'}),
          429,
        );
      });

      final repo = PretestRepository(httpClient: mockClient);
      final drafts = [
        QuestionDraftItem(
          text: 'Soal 1',
          options: ['A', 'B'],
          correctOptionIndex: 0,
        ),
      ];

      await expectLater(
        repo.saveQuestionsBatch(testId: 'test_123', questions: drafts),
        throwsA(isA<Exception>()),
      );

      // Pastikan hanya 1 kali request dan TIDAK melakukan sequential retry!
      expect(requestCount, equals(1));
    });

    test('saveQuestionsBatch performs sequential fallback on 400 (legacy server) using client qid', () async {
      int callIndex = 0;
      final List<Map<String, dynamic>> requestsPayloads = [];

      final mockClient = MockClient((request) async {
        callIndex++;
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        requestsPayloads.add(payload);

        if (callIndex == 1) {
          // Batch pertama ditolak karena legacy server tidak kenal field questions
          return http.Response(
            jsonEncode({'error': 'Field tidak sah ditemukan dalam payload: questions'}),
            400,
          );
        }

        // Sequential requests selanjutnya sukses
        return http.Response(
          jsonEncode({'success': true, 'qid': payload['qid']}),
          200,
        );
      });

      final repo = PretestRepository(httpClient: mockClient);
      final draft1 = QuestionDraftItem(
        qid: 'idempotent_q1',
        text: 'Soal 1',
        options: ['A', 'B'],
        correctOptionIndex: 0,
      );
      final draft2 = QuestionDraftItem(
        qid: 'idempotent_q2',
        text: 'Soal 2',
        options: ['C', 'D'],
        correctOptionIndex: 1,
      );

      final count = await repo.saveQuestionsBatch(
        testId: 'test_123',
        questions: [draft1, draft2],
        startOrderIndex: 3,
      );

      expect(count, equals(2));
      // 1 batch attempt + 2 sequential attempts = 3 total HTTP calls
      expect(callIndex, equals(3));

      // Verifikasi sequential fallback mempertahankan client qid & orderIndex
      expect(requestsPayloads[1]['qid'], equals('idempotent_q1'));
      expect(requestsPayloads[1]['orderIndex'], equals(3));
      expect(requestsPayloads[2]['qid'], equals('idempotent_q2'));
      expect(requestsPayloads[2]['orderIndex'], equals(4));
    });
  });

  group('4. UI Integration: Meeting Detail Screen Question Management & Bulk Import', () {
    testWidgets('Renders bulk import action button and dialog preview works', (tester) async {
      final authProvider = _createStaffAuth();

      final testMeeting = Meeting(
        id: 'meet_01',
        classId: 'cls_1',
        number: 1,
        title: 'Pertemuan 1',
        description: 'Pengantar Jaringan Komputer',
        pretestId: 'test_123',
        status: ContentStatus.draft,
      );

      final qOld = Question(
        id: 'q_legacy_01',
        text: 'Soal Lama (orderIndex 0)',
        options: const ['Opsi 1', 'Opsi 2', 'Opsi 3', 'Opsi 4', 'Opsi 5'],
        orderIndex: 0,
      );

      final mockRepo = MockPretestRepoForOrderTest(
        initialQuestions: [qOld],
        status: ContentStatus.draft,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: MeetingDetailScreen(
                meetingId: 'meet_01',
                initialMeeting: testMeeting,
                pretestRepository: mockRepo,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Buka sheet kelola soal
      final manageBtn = find.text('Kelola Soal');
      expect(manageBtn, findsOneWidget);
      await tester.ensureVisible(manageBtn);
      await tester.tap(manageBtn);
      await tester.pumpAndSettle();

      // Verifikasi Tombol "Tambah Soal" dan "Impor Massal" ada
      expect(find.text('Tambah Soal'), findsOneWidget);
      final bulkImportBtn = find.text('Impor Massal');
      expect(bulkImportBtn, findsOneWidget);

      // Buka modal Impor Massal
      await tester.tap(bulkImportBtn);
      await tester.pumpAndSettle();

      expect(find.text('Impor Soal Sekaligus'), findsOneWidget);
      expect(find.text('Contoh Aiken (A–E)'), findsOneWidget);

      // Klik tombol Contoh Aiken (A–E)
      await tester.tap(find.text('Contoh Aiken (A–E)'));
      await tester.pumpAndSettle();

      // Verifikasi preview real-time validasi menampilkan 2 soal valid
      expect(find.textContaining('Terdeteksi 2 soal valid'), findsOneWidget);
      final saveBulkBtn = find.text('Simpan 2 Soal');
      expect(saveBulkBtn, findsOneWidget);

      // Simpan soal massal
      await tester.tap(saveBulkBtn);
      await tester.pumpAndSettle();

      expect(mockRepo.lastBatchQuestions?.length, equals(2));
      // startOrderIndex harus currentQuestionCount (1) + 1 = 2
      expect(mockRepo.lastStartOrderIndex, equals(2));
    });

    testWidgets('Editing older question with orderIndex <= 0 passes visualIndex to prevent throwing to bottom', (tester) async {
      final authProvider = _createStaffAuth();

      final testMeeting = Meeting(
        id: 'meet_01',
        classId: 'cls_1',
        number: 1,
        title: 'Pertemuan 1',
        description: 'Pengantar Jaringan Komputer',
        pretestId: 'test_123',
        status: ContentStatus.draft,
      );

      final qOld = Question(
        id: 'q_legacy_first',
        text: 'Soal Lama Urutan Visual Pertama',
        options: const ['A', 'B', 'C', 'D', 'E'],
        orderIndex: 0,
      );

      final mockRepo = MockPretestRepoForOrderTest(
        initialQuestions: [qOld],
        status: ContentStatus.draft,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: MeetingDetailScreen(
                meetingId: 'meet_01',
                initialMeeting: testMeeting,
                pretestRepository: mockRepo,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final manageBtn = find.text('Kelola Soal');
      expect(manageBtn, findsOneWidget);
      await tester.ensureVisible(manageBtn);
      await tester.tap(manageBtn);
      await tester.pumpAndSettle();

      // Klik Edit pada soal lama nomor 1 (visual index 1)
      final editBtn = find.text('Edit');
      expect(editBtn, findsOneWidget);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      expect(find.text('Edit Soal'), findsOneWidget);

      // Klik Simpan
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Verifikasi: visual index (1) diteruskan sebagai orderIndex sehingga soal tidak terlempar ke bawah!
      expect(mockRepo.lastSavedOrderIndex, equals(1));
      expect(mockRepo.lastSavedQuestion?.orderIndex, equals(1));
    });
  });
}
