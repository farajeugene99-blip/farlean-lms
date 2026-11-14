import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/class_member.dart';
import 'package:mobile/models/classroom.dart';
import 'package:mobile/models/content_status.dart';
import 'package:mobile/models/meeting.dart';
import 'package:mobile/presentation/class/class_detail_screen.dart';
import 'package:mobile/presentation/meeting/meeting_detail_screen.dart';
import 'package:mobile/repositories/class_repository.dart';
import 'package:mobile/repositories/meeting_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:provider/provider.dart';

import 'session_pipeline_test.dart';

class MockClassRepoForApproval extends ClassRepository {
  final Classroom mockClass;
  List<ClassMember> mockMembers;
  final ClassMember? mockMyMembership;

  String? lastUpdatedUid;
  MemberStatus? lastUpdatedStatus;
  int updateCallCount = 0;

  MockClassRepoForApproval({
    required this.mockClass,
    required this.mockMembers,
    this.mockMyMembership,
  });

  @override
  Future<Classroom?> getClass(String classId) async => mockClass;

  @override
  Future<List<ClassMember>> getClassMembers(String classId) async => List.from(mockMembers);

  @override
  Future<ClassMember?> getMyMembership(String classId, String uid) async => mockMyMembership;

  @override
  Future<void> updateMemberStatus({
    required String classId,
    required String memberUid,
    required MemberStatus status,
  }) async {
    lastUpdatedUid = memberUid;
    lastUpdatedStatus = status;
    updateCallCount++;
    // Update local state to simulate backend change
    mockMembers = mockMembers.map((m) {
      if (m.uid == memberUid) {
        return ClassMember(
          uid: m.uid,
          displayName: m.displayName,
          accountType: m.accountType,
          status: status,
          nim: m.nim,
        );
      }
      return m;
    }).toList();
  }

  @override
  Future<Map<String, double>> getClassPretestScores(String classId) async => {};

  @override
  Future<Map<String, double>> getClassPosttestScores(String classId) async => {};

  @override
  Future<Map<String, double>> getStudentScores({
    required String classId,
    required String uid,
  }) async => {};
}

class MockMeetingRepoForApproval extends MeetingRepository {
  final List<Meeting> mockMeetings;

  MockMeetingRepoForApproval({this.mockMeetings = const []});

  @override
  Future<List<Meeting>> getMeetingsByClass(String classId, {bool isStaff = false}) async => mockMeetings;

  @override
  Future<Meeting?> getMeeting(String meetingId) async {
    return mockMeetings.cast<Meeting?>().firstWhere(
      (m) => m?.id == meetingId,
      orElse: () => null,
    );
  }
}

AuthProvider _buildAuth({
  required String uid,
  required String email,
  required AccountType type,
  required UserRole role,
  required String name,
}) {
  final fakeUser = FakeUser(uid: uid, email: email);
  final mockAuth = MockAuthService(
    mockCurrentUser: fakeUser,
    mockProfileToReturn: AppUser(
      uid: uid,
      name: name,
      email: email,
      accountType: type,
      role: role,
    ),
  );
  return AuthProvider(authService: mockAuth);
}

void main() {
  group('Class Pending Sync, Sorting, Approval & FAB Tests', () {
    late Classroom testClass;
    late List<ClassMember> testMembers;
    late List<Meeting> testMeetings;

    setUp(() {
      testClass = Classroom(
        id: 'cls_01',
        name: 'Algoritma & Struktur Data',
        code: 'ALGO101',
        teacherId: 'dosen_01',
        status: 'Active',
      );

      testMembers = [
        const ClassMember(
          uid: 'student_active',
          displayName: 'Andi Aktif',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.active,
          nim: '1001',
        ),
        const ClassMember(
          uid: 'student_pending',
          displayName: 'Zulfikar Tertunda',
          accountType: AccountType.umum,
          status: MemberStatus.pending,
        ),
        const ClassMember(
          uid: 'student_active_2',
          displayName: 'Budi Santoso',
          accountType: AccountType.mahasiswa,
          status: MemberStatus.active,
          nim: '1002',
        ),
      ];

      testMeetings = [
        const Meeting(
          id: 'meet_01',
          classId: 'cls_01',
          number: 1,
          title: 'Pengenalan Algoritma',
          status: ContentStatus.published,
        ),
      ];
    });

    // =========================================================================
    // 1. PENDING MEMBERSHIP GATE DI DETAIL PERTEMUAN
    // =========================================================================
    testWidgets('1. Anggota pending terkunci saat membuka detail pertemuan dengan banner Menunggu Persetujuan', (tester) async {
      final mockClassRepo = MockClassRepoForApproval(
        mockClass: testClass,
        mockMembers: testMembers,
        mockMyMembership: const ClassMember(
          uid: 'student_pending',
          displayName: 'Zulfikar Tertunda',
          accountType: AccountType.umum,
          status: MemberStatus.pending,
        ),
      );
      final mockMeetingRepo = MockMeetingRepoForApproval(mockMeetings: testMeetings);

      final authProvider = _buildAuth(
        uid: 'student_pending',
        email: 'zulfikar@gmail.com',
        type: AccountType.umum,
        role: UserRole.user,
        name: 'Zulfikar Tertunda',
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
              meetingId: 'meet_01',
              initialMeeting: testMeetings.first,
              meetingRepository: mockMeetingRepo,
              classRepository: mockClassRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Memastikan banner & instruksi pending tampil, bukan konten modul
      expect(find.text('Pendaftaran Menunggu Persetujuan'), findsOneWidget);
      expect(find.textContaining('sedang menunggu konfirmasi dari Dosen Pengampu'), findsOneWidget);
      expect(find.text('Modul Pembelajaran'), findsNothing);
    });

    // =========================================================================
    // 2. SORTING ANGGOTA PENDING DI PALING ATAS PADA TAB ANGGOTA
    // =========================================================================
    testWidgets('2. Anggota pending otomatis diurutkan di paling atas daftar anggota kelas', (tester) async {
      final mockClassRepo = MockClassRepoForApproval(
        mockClass: testClass,
        mockMembers: testMembers,
      );
      final mockMeetingRepo = MockMeetingRepoForApproval(mockMeetings: testMeetings);

      final authProvider = _buildAuth(
        uid: 'dosen_01',
        email: 'dosen@farlean.edu',
        type: AccountType.dosen,
        role: UserRole.guru,
        name: 'Bapak Dosen',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: ClassDetailScreen(
              classId: 'cls_01',
              classRepository: mockClassRepo,
              meetingRepository: mockMeetingRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Beralih ke tab Anggota Kelas
      await tester.tap(find.text('Anggota Kelas'));
      await tester.pumpAndSettle();

      // Mencari ListTile anggota di ListView
      final listTiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(listTiles.isNotEmpty, isTrue);

      // Anggota pertama harus 'Zulfikar Tertunda' (status pending), meskipun namanya berawalan Z
      final firstTitle = listTiles.first.title as Text;
      expect(firstTitle.data, equals('Zulfikar Tertunda'));
    });

    // =========================================================================
    // 3. QUICK ACTION BUTTONS (APPROVE / REJECT) UNTUK DOSEN/OWNER
    // =========================================================================
    testWidgets('3. Dosen/Owner dapat menyetujui (Approve) anggota pending menjadi active', (tester) async {
      final mockClassRepo = MockClassRepoForApproval(
        mockClass: testClass,
        mockMembers: testMembers,
      );
      final mockMeetingRepo = MockMeetingRepoForApproval(mockMeetings: testMeetings);

      final authProvider = _buildAuth(
        uid: 'dosen_01',
        email: 'dosen@farlean.edu',
        type: AccountType.dosen,
        role: UserRole.guru,
        name: 'Bapak Dosen',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: ClassDetailScreen(
              classId: 'cls_01',
              classRepository: mockClassRepo,
              meetingRepository: mockMeetingRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Anggota Kelas'));
      await tester.pumpAndSettle();

      // Tombol approve (check_circle) harus ada untuk Zulfikar Tertunda
      final approveButton = find.byTooltip('Setujui');
      expect(approveButton, findsOneWidget);

      final rejectButton = find.byTooltip('Tolak');
      expect(rejectButton, findsOneWidget);

      // Ketuk tombol Setujui
      await tester.tap(approveButton);
      await tester.pumpAndSettle();

      // Muncul dialog konfirmasi
      expect(find.text('Setujui Anggota'), findsOneWidget);
      expect(find.textContaining('Apakah Anda yakin ingin menyetujui Zulfikar Tertunda'), findsOneWidget);

      // Konfirmasi persetujuan
      final confirmBtn = find.widgetWithText(ElevatedButton, 'Setujui');
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      // Verifikasi updateMemberStatus terpanggil dengan 'active'
      expect(mockClassRepo.updateCallCount, equals(1));
      expect(mockClassRepo.lastUpdatedUid, equals('student_pending'));
      expect(mockClassRepo.lastUpdatedStatus, equals(MemberStatus.active));
      expect(find.text('Berhasil menyetujui anggota kelas.'), findsOneWidget);
    });

    testWidgets('4. Dosen/Owner dapat menolak (Reject) pendaftaran anggota pending', (tester) async {
      final mockClassRepo = MockClassRepoForApproval(
        mockClass: testClass,
        mockMembers: testMembers,
      );
      final mockMeetingRepo = MockMeetingRepoForApproval(mockMeetings: testMeetings);

      final authProvider = _buildAuth(
        uid: 'dosen_01',
        email: 'dosen@farlean.edu',
        type: AccountType.dosen,
        role: UserRole.guru,
        name: 'Bapak Dosen',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: ClassDetailScreen(
              classId: 'cls_01',
              classRepository: mockClassRepo,
              meetingRepository: mockMeetingRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Anggota Kelas'));
      await tester.pumpAndSettle();

      // Ketuk tombol Tolak
      final rejectButton = find.byTooltip('Tolak');
      await tester.tap(rejectButton);
      await tester.pumpAndSettle();

      // Muncul dialog konfirmasi penolakan
      expect(find.text('Tolak Anggota'), findsOneWidget);
      expect(find.textContaining('Apakah Anda yakin ingin menolak permohonan Zulfikar Tertunda'), findsOneWidget);

      // Konfirmasi tolak
      final confirmRejectBtn = find.widgetWithText(ElevatedButton, 'Tolak');
      await tester.tap(confirmRejectBtn);
      await tester.pumpAndSettle();

      // Verifikasi updateMemberStatus terpanggil dengan 'removed'
      expect(mockClassRepo.updateCallCount, equals(1));
      expect(mockClassRepo.lastUpdatedUid, equals('student_pending'));
      expect(mockClassRepo.lastUpdatedStatus, equals(MemberStatus.removed));
      expect(find.text('Berhasil menolak pendaftaran anggota kelas.'), findsOneWidget);
    });

    // =========================================================================
    // 4. FAB HIDING PADA TAB NON-MEETING & BOTTOM PADDING LISTVIEW
    // =========================================================================
    testWidgets('5. FAB + Tambah Pertemuan tampil di tab Pertemuan dan disembunyikan saat pindah ke tab lain', (tester) async {
      final mockClassRepo = MockClassRepoForApproval(
        mockClass: testClass,
        mockMembers: testMembers,
      );
      final mockMeetingRepo = MockMeetingRepoForApproval(mockMeetings: testMeetings);

      final authProvider = _buildAuth(
        uid: 'dosen_01',
        email: 'dosen@farlean.edu',
        type: AccountType.dosen,
        role: UserRole.guru,
        name: 'Bapak Dosen',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: ClassDetailScreen(
              classId: 'cls_01',
              classRepository: mockClassRepo,
              meetingRepository: mockMeetingRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Di tab Pertemuan (index 0), FAB harus muncul
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.text('Tambah Pertemuan'), findsOneWidget);

      // Pindah ke tab Rekap Nilai (index 1)
      await tester.tap(find.text('Rekap Nilai'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);

      // Pindah ke tab Absensi (index 2)
      await tester.tap(find.text('Absensi'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);

      // Pindah ke tab Anggota Kelas (index 3)
      await tester.tap(find.text('Anggota Kelas'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);

      // Verifikasi bottom padding pada ListView anggota (88px bottom padding)
      final memberListView = tester.widget<ListView>(find.byType(ListView).last);
      expect(memberListView.padding, equals(const EdgeInsets.fromLTRB(16, 8, 16, 88)));

      // Pindah kembali ke tab Pertemuan (index 0)
      await tester.tap(find.text('Pertemuan'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsOneWidget);
    });
  });
}
