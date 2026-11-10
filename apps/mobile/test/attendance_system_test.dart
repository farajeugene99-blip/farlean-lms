import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/attendance_record.dart';
import 'package:mobile/models/attendance_session.dart';
import 'package:mobile/models/class_member.dart';
import 'package:mobile/models/classroom.dart';
import 'package:mobile/models/meeting.dart';
import 'package:mobile/presentation/class/widgets/class_attendance_tab.dart';
import 'package:mobile/presentation/class/widgets/qr_attendance_dialog.dart';
import 'package:mobile/presentation/class/widgets/qr_scanner_dialog.dart';
import 'package:mobile/presentation/class/widgets/qr_widget.dart';
import 'package:mobile/presentation/meeting/meeting_detail_screen.dart';
import 'package:mobile/models/content_status.dart';
import 'session_pipeline_test.dart';
import 'package:mobile/repositories/attendance_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:provider/provider.dart';

class FakeAttendanceRepo extends AttendanceRepository {
  List<AttendanceRecord> mockRecords;
  AttendanceSession? createdSession;
  bool isSessionClosed = false;

  FakeAttendanceRepo({
    this.mockRecords = const [],
    this.createdSession,
  }) : super();

  @override
  Future<List<AttendanceRecord>> getAttendanceForMeeting(String meetingId) async {
    return mockRecords.where((r) => r.meetingId == meetingId).toList();
  }

  @override
  Future<List<AttendanceRecord>> getStudentAttendanceForClass({
    required String classId,
    required String studentId,
  }) async {
    return mockRecords.where((r) => r.classId == classId && r.studentId == studentId).toList();
  }

  @override
  Future<AttendanceSession> createAttendanceSession({
    required String classId,
    required String meetingId,
    required String lecturerUid,
    int durationMinutes = 15,
  }) async {
    final now = DateTime.now();
    createdSession = AttendanceSession(
      id: 'session_mock_123',
      classId: classId,
      meetingId: meetingId,
      sessionCode: 'K7M8P2',
      createdBy: lecturerUid,
      createdAt: now,
      expiresAt: now.add(Duration(minutes: durationMinutes)),
      isActive: true,
    );
    return createdSession!;
  }

  @override
  Future<void> deactivateAttendanceSession(String sessionId) async {
    isSessionClosed = true;
  }

  @override
  Future<void> saveBatchAttendance({
    required String classId,
    required String meetingId,
    required List<AttendanceRecord> records,
    required String actorUid,
  }) async {
    mockRecords = List.from(records);
  }

  @override
  Future<Map<String, dynamic>> submitQrAttendance({
    required String classId,
    required String meetingId,
    String? sessionCode,
    String? sessionId,
    required String idToken,
  }) async {
    if (sessionCode == 'EXPIRED' || sessionCode == 'INVALID') {
      throw Exception('Kode QR absensi telah kedaluwarsa atau tidak valid.');
    }
    return {
      'success': true,
      'message': 'Absensi pertemuan berhasil dicatat sebagai Hadir!',
      'alreadyRecorded': false,
    };
  }
}

void main() {
  group('1. Attendance Models Unit Tests', () {
    test('AttendanceRecord fromMap & toMap serialization with deterministic ID', () {
      final docId = AttendanceRecord.generateId(meetingId: 'meet_01', studentId: 'student_99');
      expect(docId, equals('meet_01_student_99'));

      final record = AttendanceRecord(
        id: docId,
        classId: 'class_a',
        meetingId: 'meet_01',
        studentId: 'student_99',
        studentNameSnapshot: 'Ahmad Fauzi',
        status: AttendanceStatus.hadir,
        attendanceMethod: AttendanceMethod.qr,
        recordedAt: DateTime(2026, 11, 5, 8, 30),
      );

      final map = record.toMap();
      expect(map['class_id'], equals('class_a'));
      expect(map['meeting_id'], equals('meet_01'));
      expect(map['student_id'], equals('student_99'));
      expect(map['status'], equals('hadir'));
      expect(map['attendance_method'], equals('qr'));

      final reconstructed = AttendanceRecord.fromMap(map, docId);
      expect(reconstructed.id, equals('meet_01_student_99'));
      expect(reconstructed.studentNameSnapshot, equals('Ahmad Fauzi'));
      expect(reconstructed.status, equals(AttendanceStatus.hadir));
      expect(reconstructed.attendanceMethod, equals(AttendanceMethod.qr));
    });

    test('AttendanceSession short code generation and validity check', () {
      final code = AttendanceSession.generateShortCode();
      expect(code.length, equals(6));
      expect(code, matches(RegExp(r'^[A-Z0-9]{6}$')));

      final now = DateTime.now();
      final validSession = AttendanceSession(
        id: 'ses_1',
        classId: 'c1',
        meetingId: 'm1',
        sessionCode: 'A7K9P2',
        createdBy: 'teacher_1',
        createdAt: now,
        expiresAt: now.add(const Duration(minutes: 10)),
        isActive: true,
      );
      expect(validSession.isExpired, isFalse);
      expect(validSession.isValid, isTrue);

      final expiredSession = AttendanceSession(
        id: 'ses_2',
        classId: 'c1',
        meetingId: 'm1',
        sessionCode: 'X1Y2Z3',
        createdBy: 'teacher_1',
        createdAt: now.subtract(const Duration(minutes: 20)),
        expiresAt: now.subtract(const Duration(minutes: 5)),
        isActive: true,
      );
      expect(expiredSession.isExpired, isTrue);
      expect(expiredSession.isValid, isFalse);
    });

    test('AttendanceStatus displayName and fallback parsing', () {
      expect(AttendanceStatus.fromValue('hadir').displayName, equals('Hadir'));
      expect(AttendanceStatus.fromValue('tidak_hadir').displayName, equals('Tidak Hadir'));
      expect(AttendanceStatus.fromValue('sakit').displayName, equals('Sakit'));
      expect(AttendanceStatus.fromValue('izin').displayName, equals('Izin'));
      expect(AttendanceStatus.fromValue('UNKNOWN'), equals(AttendanceStatus.hadir));
    });
  });

  group('2. AttendanceRepository Network Integration Tests', () {
    test('submitQrAttendance sends payload with authorization header', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/api/classes'));
        expect(request.headers['Authorization'], equals('Bearer test-token-123'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['classId'], equals('class_101'));
        expect(body['meetingId'], equals('meet_202'));
        expect(body['sessionCode'], equals('K7M8P2'));

        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Absensi pertemuan berhasil dicatat sebagai Hadir!',
          }),
          200,
        );
      });

      final repo = AttendanceRepository(httpClient: mockClient);
      final res = await repo.submitQrAttendance(
        classId: 'class_101',
        meetingId: 'meet_202',
        sessionCode: 'k7m8p2',
        idToken: 'test-token-123',
      );

      expect(res['success'], isTrue);
    });

    test('submitQrAttendance throws on error response', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'Sesi absensi QR telah kedaluwarsa.'}),
          400,
        );
      });

      final repo = AttendanceRepository(httpClient: mockClient);
      expect(
        () => repo.submitQrAttendance(
          classId: 'class_101',
          meetingId: 'meet_202',
          sessionCode: 'ABCDEF',
          idToken: 'token',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('3. QR Attendance Dialogs & Widgets Tests', () {
    testWidgets('QrWidget renders CustomPaint without crashing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: QrWidget(
                data: 'FARLEAN_ATTENDANCE_TEST_DATA',
                size: 150,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('QrAttendanceDialog creates session and displays 6-character short code', (tester) async {
      final fakeRepo = FakeAttendanceRepo();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QrAttendanceDialog(
              classId: 'class_x',
              meetingId: 'meet_y',
              meetingNumber: 1,
              meetingTitle: 'Pengenalan Algoritma',
              lecturerUid: 'dosen_1',
              attendanceRepository: fakeRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Memastikan kode sesi 6-karakter tampil jelas
      expect(find.text('K7M8P2'), findsOneWidget);
      expect(find.text('KODE SESI MAHASISWA'), findsOneWidget);
      expect(find.text('Akhiri Sesi'), findsOneWidget);
    });

    testWidgets('QrScannerDialog validates short code input, prominent camera button, and gallery button', (tester) async {
      final fakeRepo = FakeAttendanceRepo();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: QrScannerDialog(
              classId: 'class_x',
              meetingId: 'meet_y',
              meetingNumber: 1,
              meetingTitle: 'Pengenalan Algoritma',
              attendanceRepository: fakeRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Catat Kehadiran'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      // Tombol kamera yang menonjol dan tombol galeri
      expect(find.text('Buka Kamera / Scan QR'), findsOneWidget);
      expect(find.text('Pilih Foto QR dari Galeri'), findsOneWidget);
      expect(find.text('atau masukkan kode manual'), findsOneWidget);

      // Submit kosong memicu error pesan
      await tester.tap(find.text('Catat Kehadiran'));
      await tester.pumpAndSettle();

      expect(find.text('Silakan masukkan Kode Sesi Absensi.'), findsOneWidget);

      // Submit input dengan classId/meetingId yang tidak cocok memicu penolakan konteks
      final mismatchedJson = jsonEncode({
        'type': 'attendance_session',
        'sessionId': 's123',
        'classId': 'OTHER_CLASS',
        'meetingId': 'meet_y',
        'code': 'A7K9P2',
      });
      await tester.enterText(find.byType(TextField), mismatchedJson);
      await tester.tap(find.text('Catat Kehadiran'));
      await tester.pumpAndSettle();

      expect(find.text('Kode QR ini bukan untuk kelas ini.'), findsOneWidget);
    });

    test('QrCodePayload parser parses JSON, URLs, and 6-char strings correctly', () {
      // 1. JSON
      final jsonPayload = jsonEncode({
        'type': 'attendance_session',
        'sessionId': 'session_abc',
        'classId': 'class_1',
        'meetingId': 'meeting_1',
        'code': 'k7m8p2',
      });
      final parsedJson = QrCodePayload.parse(jsonPayload);
      expect(parsedJson, isNotNull);
      expect(parsedJson!.sessionCode, equals('K7M8P2'));
      expect(parsedJson.sessionId, equals('session_abc'));
      expect(parsedJson.classId, equals('class_1'));
      expect(parsedJson.meetingId, equals('meeting_1'));

      // 2. URL with query parameter
      final urlPayload = 'https://farlean.edu/attend?code=j9k8l7&sessionId=ses_99';
      final parsedUrl = QrCodePayload.parse(urlPayload);
      expect(parsedUrl, isNotNull);
      expect(parsedUrl!.sessionCode, equals('J9K8L7'));
      expect(parsedUrl.sessionId, equals('ses_99'));

      // 3. Raw 6-char code
      final rawCode = 'x1y2z3';
      final parsedRaw = QrCodePayload.parse(rawCode);
      expect(parsedRaw, isNotNull);
      expect(parsedRaw!.sessionCode, equals('X1Y2Z3'));

      // 4. Invalid raw
      expect(QrCodePayload.parse('   '), isNull);
      expect(QrCodePayload.parse('??!!'), isNull);
    });
  });

  group('4. ClassAttendanceTab UI Widget Tests', () {
    final testClassroom = Classroom(
      id: 'c1',
      name: 'Matematika Diskrit',
      code: 'MTK101',
      teacherId: 'teacher_1',
      status: 'Active',
    );

    final testMeetings = [
      Meeting(
        id: 'm1',
        classId: 'c1',
        number: 1,
        title: 'Logika Proposisi',
        date: DateTime(2026, 11, 5, 8, 0),
      ),
      Meeting(
        id: 'm2',
        classId: 'c1',
        number: 2,
        title: 'Himpunan & Relasi',
        date: DateTime(2026, 11, 12, 8, 0),
      ),
    ];

    final testMembers = [
      const ClassMember(
        uid: 'teacher_1',
        displayName: 'Dr. Hendra',
        accountType: AccountType.dosen,
        status: MemberStatus.active,
      ),
      const ClassMember(
        uid: 'student_1',
        displayName: 'Budi Santoso',
        accountType: AccountType.mahasiswa,
        status: MemberStatus.active,
        nim: '210001',
      ),
      const ClassMember(
        uid: 'student_2',
        displayName: 'Siti Rahma',
        accountType: AccountType.mahasiswa,
        status: MemberStatus.active,
        nim: '210002',
      ),
    ];

    testWidgets('Staff View renders KPI chips, student list, and status toggle buttons', (tester) async {
      final fakeRepo = FakeAttendanceRepo(
        mockRecords: [
          AttendanceRecord(
            id: 'm1_student_1',
            classId: 'c1',
            meetingId: 'm1',
            studentId: 'student_1',
            studentNameSnapshot: 'Budi Santoso',
            status: AttendanceStatus.hadir,
            attendanceMethod: AttendanceMethod.qr,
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
            body: ClassAttendanceTab(
              classroom: testClassroom,
              meetings: testMeetings,
              members: testMembers,
              isOwner: true,
              isStaff: true,
              currentUid: 'teacher_1',
              attendanceRepository: fakeRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verifikasi KPI chips
      expect(find.text('Hadir'), findsWidgets);
      expect(find.text('Tidak Hadir'), findsWidgets);
      expect(find.text('Sakit'), findsWidgets);
      expect(find.text('Izin'), findsWidgets);

      // Verifikasi nama mahasiswa
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Siti Rahma'), findsOneWidget);
    });

    testWidgets('Student View renders attendance progress and list of meetings', (tester) async {
      final fakeRepo = FakeAttendanceRepo(
        mockRecords: [
          AttendanceRecord(
            id: 'm1_student_1',
            classId: 'c1',
            meetingId: 'm1',
            studentId: 'student_1',
            studentNameSnapshot: 'Budi Santoso',
            status: AttendanceStatus.hadir,
            attendanceMethod: AttendanceMethod.qr,
            recordedAt: DateTime(2026, 11, 5, 8, 15),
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
            body: ClassAttendanceTab(
              classroom: testClassroom,
              meetings: testMeetings,
              members: testMembers,
              isOwner: false,
              isStaff: false,
              currentUid: 'student_1',
              attendanceRepository: fakeRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Tingkat Kehadiran Anda'), findsOneWidget);
      expect(find.text('1 dari 2 Pertemuan Hadir'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Logika Proposisi'), findsOneWidget);
      expect(find.text('Isi Absen'), findsOneWidget); // Untuk pertemuan 2 yang belum diisi
    });
  });

  group('5. MeetingDetailScreen Student Attendance Entry', () {
    testWidgets('Student sees "Isi Absensi / Scan QR" button and tapping opens QrScannerDialog', (tester) async {
      final fakeUser = FakeUser(uid: 'student_01', email: 'mhs01@mhs.unesa.ac.id');
      final mockAuth = MockAuthService(
        mockCurrentUser: fakeUser,
        mockProfileToReturn: const AppUser(
          uid: 'student_01',
          name: 'Mahasiswa 01',
          email: 'mhs01@mhs.unesa.ac.id',
          accountType: AccountType.mahasiswa,
          role: UserRole.user,
        ),
      );
      final authProvider = AuthProvider(authService: mockAuth);
      final fakeAttendanceRepo = FakeAttendanceRepo();
      final meeting = Meeting(
        id: 'm_101',
        classId: 'c_101',
        number: 1,
        title: 'Jaringan Komputer Dasar',
        status: ContentStatus.published,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: MeetingDetailScreen(
              meetingId: meeting.id,
              initialMeeting: meeting,
              attendanceRepository: fakeAttendanceRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final btnFinder = find.text('Isi Absensi / Scan QR');
      expect(btnFinder, findsOneWidget);

      await tester.tap(btnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(QrScannerDialog), findsOneWidget);
      expect(find.text('Buka Kamera / Scan QR'), findsOneWidget);
      expect(find.text('Pilih Foto QR dari Galeri'), findsOneWidget);
      expect(find.text('atau masukkan kode manual'), findsOneWidget);
    });
  });
}
