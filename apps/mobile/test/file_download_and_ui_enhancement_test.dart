import 'dart:async';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/material_content.dart';
import 'package:mobile/presentation/common/skeleton_box.dart';
import 'package:mobile/presentation/common/taptic_card.dart';
import 'package:mobile/presentation/material/material_reader_screen.dart';
import 'package:mobile/repositories/material_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:mobile/services/file_download_service.dart';
import 'package:provider/provider.dart';

import 'session_pipeline_test.dart';

class _FakeMaterialRepo extends MaterialRepository {
  final MaterialContent? material;
  _FakeMaterialRepo({this.material});

  @override
  Future<MaterialContent?> getMaterial(String id) async => material;

  @override
  Future<void> recordMateriOpened({
    required String classId,
    required String meetingId,
    required String materiId,
    required String uid,
  }) async {}
}

class _MockDownloadServiceForTest extends FileDownloadService {
  bool downloadCalled = false;
  String? lastRawUrl;
  String? lastFileName;
  bool shouldSucceed = true;
  String? fakeFilePath;

  _MockDownloadServiceForTest({this.shouldSucceed = true, this.fakeFilePath});

  @override
  Future<DownloadResult> downloadFile({
    required String rawUrl,
    required String targetFileName,
    void Function(int receivedBytes, int totalBytes, double? progressPercent)? onProgress,
  }) async {
    downloadCalled = true;
    lastRawUrl = rawUrl;
    lastFileName = targetFileName;

    // Simulasikan progres
    onProgress?.call(512, 1024, 50.0);
    onProgress?.call(1024, 1024, 100.0);

    if (shouldSucceed) {
      return DownloadResult(
        success: true,
        fileName: targetFileName,
        filePath: fakeFilePath ?? '/dummy/Download/$targetFileName',
        totalBytes: 1024,
      );
    } else {
      return const DownloadResult(
        success: false,
        errorMessage: 'Koneksi terputus saat mengunduh',
      );
    }
  }
}

AuthProvider _createStaffAuth() {
  final fakeUser = FakeUser(uid: 'teacher_01', email: 'guru@farlean.edu');
  final mockAuth = MockAuthService(
    mockCurrentUser: fakeUser,
    mockProfileToReturn: const AppUser(
      uid: 'teacher_01',
      name: 'Guru Pembimbing',
      email: 'guru@farlean.edu',
      accountType: AccountType.dosen,
      role: UserRole.guru,
    ),
  );
  return AuthProvider(authService: mockAuth);
}

Widget _wrap(Widget child, {AuthProvider? auth}) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    locale: const Locale('id'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      FlutterQuillLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: ChangeNotifierProvider<AuthProvider>.value(
      value: auth ?? _createStaffAuth(),
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. FileDownloadService Unit & Edge-Case Tests', () {
    test('Pencegahan Crash NaN/Infinity saat totalBytes <= 0 (Chunked Transfer)', () async {
      // Mock HTTP streaming response tanpa header Content-Length (totalBytes <= 0)
      final mockClient = MockClient.streaming((request, bodyStream) async {
        final stream = Stream<List<int>>.fromIterable([
          [1, 2, 3],
          [4, 5, 6],
        ]);
        return http.StreamedResponse(stream, 200); // no contentLength
      });

      final service = FileDownloadService(httpClient: mockClient, enableNotifications: false);

      final List<double?> capturedPercents = [];
      int capturedReceived = 0;
      int capturedTotal = 0;

      final result = await service.downloadFile(
        rawUrl: 'https://res.cloudinary.com/farlean/test.pdf',
        targetFileName: 'test.pdf',
        onProgress: (received, total, percent) {
          capturedReceived = received;
          capturedTotal = total;
          capturedPercents.add(percent);
        },
      );

      // Verifikasi: saat totalBytes <= 0, percent pada chunk bernilai null (bukan NaN atau Infinity)
      expect(capturedTotal, lessThanOrEqualTo(0));
      expect(capturedReceived, equals(6));
      expect(capturedPercents, isNotEmpty);
      expect(capturedPercents.first, isNull);
      expect(result.success, isTrue);
      expect(result.totalBytes, equals(6));

      // Bersihkan file hasil uji
      if (result.filePath != null) {
        final f = File(result.filePath!);
        if (f.existsSync()) f.deleteSync();
      }
    });

    test('Perhitungan Persentase Progres Presisi saat totalBytes > 0', () async {
      final mockClient = MockClient.streaming((request, bodyStream) async {
        final stream = Stream<List<int>>.fromIterable([
          List.filled(500, 1),
          List.filled(500, 2),
        ]);
        return http.StreamedResponse(stream, 200, contentLength: 1000);
      });

      final service = FileDownloadService(httpClient: mockClient, enableNotifications: false);

      final List<double?> progressSteps = [];

      final result = await service.downloadFile(
        rawUrl: 'https://res.cloudinary.com/farlean/presisi.pdf',
        targetFileName: 'presisi.pdf',
        onProgress: (received, total, percent) {
          progressSteps.add(percent);
        },
      );

      expect(result.success, isTrue);
      expect(progressSteps, isNotEmpty);
      expect(progressSteps.last, equals(100.0));

      if (result.filePath != null) {
        final f = File(result.filePath!);
        if (f.existsSync()) f.deleteSync();
      }
    });

    test('Penanganan HTTP Error 404 / 500 tidak membuat file korup', () async {
      final mockClient = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(const Stream.empty(), 404);
      });

      final service = FileDownloadService(httpClient: mockClient, enableNotifications: false);

      final result = await service.downloadFile(
        rawUrl: 'https://res.cloudinary.com/farlean/notfound.pdf',
        targetFileName: 'notfound.pdf',
      );

      expect(result.success, isFalse);
      expect(result.errorMessage, contains('404'));
      expect(result.filePath, isNull);
    });
  });

  group('2. TapticCard Widget & Micro-Interaction Tests', () {
    testWidgets('TapticCard mengecil halus saat onTapDown dan kembali saat onTapUp', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        _wrap(
          TapticCard(
            key: const Key('test_taptic_card'),
            onTap: () => tapped = true,
            child: const Text('Kartu Interaktif'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kartu Interaktif'), findsOneWidget);

      // Simulasikan Tap Down
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('test_taptic_card'))));
      await tester.pump(); // mulai ticker animasi
      await tester.pump(const Duration(milliseconds: 50)); // majukan animasi

      // Verifikasi Transform scale mengecil
      final transformFinder = find.byKey(const Key('taptic_card_transform'));
      expect(transformFinder, findsOneWidget);
      final Transform transformBefore = tester.widget(transformFinder);
      expect(transformBefore.transform.entry(0, 0), lessThan(1.0));
      expect(transformBefore.transform.entry(1, 1), lessThan(1.0));

      // Lepaskan Tap
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
      final Transform transformAfter = tester.widget(transformFinder);
      expect(transformAfter.transform.entry(0, 0), closeTo(1.0, 0.001));
      expect(transformAfter.transform.entry(1, 1), closeTo(1.0, 0.001));
    });
  });

  group('3. Skeleton Shimmer Widgets Layout Tests', () {
    testWidgets('DocumentReaderSkeleton & DashboardGridSkeleton merender struktur tanpa overflow', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  DocumentReaderSkeleton(),
                  DashboardGridSkeleton(),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(DocumentReaderSkeleton), findsOneWidget);
      expect(find.byType(DashboardGridSkeleton), findsOneWidget);
    });
  });

  group('4. MaterialReaderScreen 2-Button Action Row & Download Flow Tests', () {
    testWidgets('Menampilkan 2 tombol (Buka & Unduh PDF) dan memicu downloadFile saat tombol Unduh ditekan', (tester) async {
      const docMaterial = MaterialContent(
        id: 'doc_101',
        meetingId: 'meet_01',
        classId: 'class_01',
        title: 'Buku Pedoman Laboratorium',
        content: [{'insert': '\n'}],
        type: 'document',
        fileName: 'Pedoman_Lab.pdf',
        fileSize: 1024 * 1024 * 3,
        attachments: ['https://res.cloudinary.com/farlean/pedoman.pdf#name=Pedoman_Lab.pdf&size=3145728'],
        updatedBy: 'teacher_01',
      );

      final mockRepo = _FakeMaterialRepo(material: docMaterial);
      final mockDownload = _MockDownloadServiceForTest(
        shouldSucceed: true,
        fakeFilePath: '/storage/emulated/0/Download/Pedoman_Lab.pdf',
      );

      await tester.pumpWidget(
        _wrap(
          MaterialReaderScreen(
            materiId: 'doc_101',
            materialRepository: mockRepo,
            fileDownloadService: mockDownload,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi 2 tombol berdampingan hadir
      expect(find.byKey(const Key('material_document_open_btn')), findsOneWidget);
      expect(find.byKey(const Key('material_document_download_btn')), findsOneWidget);
      expect(find.text('Buka'), findsOneWidget);
      expect(find.text('Unduh PDF'), findsOneWidget);

      // Ketuk Unduh PDF
      await tester.tap(find.byKey(const Key('material_document_download_btn')));
      await tester.pump(); // trigger download state

      await tester.pumpAndSettle();

      expect(mockDownload.downloadCalled, isTrue);
      expect(mockDownload.lastFileName, equals('Pedoman_Lab.pdf'));

      // Verifikasi SnackBar Sukses muncul disertai tombol Buka
      expect(find.text('Berkas berhasil diunduh ke folder Download'), findsOneWidget);
      expect(find.widgetWithText(SnackBarAction, 'Buka Berkas'), findsOneWidget);
    });
  });
}
