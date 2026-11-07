import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/content_status.dart';
import 'package:mobile/models/material_content.dart';
import 'package:mobile/presentation/material/material_editor_screen.dart';
import 'package:mobile/presentation/material/material_reader_screen.dart';
import 'package:mobile/presentation/material/widgets/material_type_bottom_sheet.dart';
import 'package:mobile/repositories/material_repository.dart';
import 'package:mobile/services/auth_provider.dart';
import 'package:mobile/services/cloudinary_upload_service.dart';
import 'package:provider/provider.dart';

import 'assignment_file_upload_test.dart';
import 'session_pipeline_test.dart';

class MockMaterialRepoForSplitTest extends MaterialRepository {
  MaterialContent? lastCreated;
  MaterialContent? lastUpdated;
  final Map<String, MaterialContent> storage = {};

  @override
  Future<String> createMaterial(MaterialContent material) async {
    lastCreated = material;
    storage[material.id.isEmpty ? 'gen_id' : material.id] = material;
    return material.id.isEmpty ? 'gen_id' : material.id;
  }

  @override
  Future<void> updateMaterial(MaterialContent material) async {
    lastUpdated = material;
    storage[material.id] = material;
  }

  @override
  Future<MaterialContent?> getMaterial(String materiId) async {
    return storage[materiId];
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
  group('1. CloudinaryUploadService formatFileSize Unit Tests', () {
    test('Format berbagai ukuran bytes dengan desimal presisi', () {
      expect(CloudinaryUploadService.formatFileSize(0), equals('0 B'));
      expect(CloudinaryUploadService.formatFileSize(-100), equals('0 B'));
      expect(CloudinaryUploadService.formatFileSize(512), equals('512.0 B'));
      expect(CloudinaryUploadService.formatFileSize(1024), equals('1.0 KB'));
      expect(CloudinaryUploadService.formatFileSize(2048), equals('2.0 KB'));
      expect(CloudinaryUploadService.formatFileSize(1024 * 1024), equals('1.0 MB'));
      expect(CloudinaryUploadService.formatFileSize((1.5 * 1024 * 1024).toInt()), equals('1.5 MB'));
      expect(CloudinaryUploadService.formatFileSize(10 * 1024 * 1024), equals('10.0 MB'));
      expect(CloudinaryUploadService.formatFileSize(1024 * 1024 * 1024), equals('1.0 GB'));
    });
  });

  group('2. MaterialContent Model & Heuristic 4-Langkah Tests', () {
    test('Data baru dengan type eksplisit membaca type dengan benar', () {
      final docMap = {
        'title': 'Modul PDF',
        'type': 'document',
        'file_name': 'Modul_1.pdf',
        'file_size': 1024 * 500,
        'attachments': ['https://res.cloudinary.com/farlean/modul.pdf#name=Modul_1.pdf&size=512000'],
      };
      final mat = MaterialContent.fromMap(docMap, id: 'm1');
      expect(mat.isDocument, isTrue);
      expect(mat.isArticle, isFalse);
      expect(mat.resolvedFileName, equals('Modul_1.pdf'));
      expect(mat.resolvedFileSize, equals(512000));
    });

    test('Data lama (type == null) dengan artikel kaya format tetap menjadi article', () {
      final legacyArticleMap = {
        'title': 'Materi Bab 1',
        'content': [
          {'insert': 'Pengantar\n', 'attributes': {'header': 1}},
          {'insert': 'Ini adalah materi artikel panjang yang berformat tebal. ', 'attributes': {'bold': true}},
          {'insert': '📎 Lampiran: Modul.pdf\n', 'attributes': {'link': 'https://res.cloudinary.com/modul.pdf'}},
        ],
        'attachments': ['https://res.cloudinary.com/modul.pdf#name=Modul.pdf&size=1024'],
      };
      final mat = MaterialContent.fromMap(legacyArticleMap, id: 'm2');
      expect(mat.isArticle, isTrue);
      expect(mat.isDocument, isFalse);
    });

    test('Data lama (type == null) dengan embed gambar tetap menjadi article', () {
      final legacyImageArticleMap = {
        'title': 'Materi Gambar',
        'content': [
          {'insert': {'image': 'https://res.cloudinary.com/gambar.png'}},
          {'insert': '\n📎 Lampiran: Modul.pdf\n'},
        ],
        'attachments': ['https://res.cloudinary.com/modul.pdf'],
      };
      final mat = MaterialContent.fromMap(legacyImageArticleMap, id: 'm3');
      expect(mat.isArticle, isTrue);
    });

    test('Data lama (type == null) yang hanya berisi lampiran/kosong beralih menjadi document', () {
      final legacyDocMap = {
        'title': 'Hanya Berkas',
        'content': [
          {'insert': '📎 Lampiran: Silabus.pdf\n', 'attributes': {'link': 'https://res.cloudinary.com/silabus.pdf'}},
        ],
        'attachments': ['https://res.cloudinary.com/silabus.pdf#name=Silabus.pdf&size=2048'],
      };
      final mat = MaterialContent.fromMap(legacyDocMap, id: 'm4');
      expect(mat.isDocument, isTrue);
      expect(mat.resolvedFileName, equals('Silabus.pdf'));
    });

    test('plainTextInstructions membersihkan baris legacy 📎 Lampiran: secara tuntas', () {
      final mat = MaterialContent(
        id: 'm5',
        meetingId: 'meet_1',
        classId: 'c1',
        title: 'Dokumen Instruksi',
        content: [
          {'insert': 'Silakan pelajari materi ini sebelum kuis.\n'},
          {'insert': '📎 Lampiran: Panduan.pdf\n'},
        ],
        updatedBy: 'u1',
      );
      expect(mat.plainTextInstructions, equals('Silakan pelajari materi ini sebelum kuis.'));
      expect(mat.plainTextInstructions.contains('📎 Lampiran:'), isFalse);
    });

    test('resolvedFileName tidak pernah menghasilkan string "null"', () {
      final matNoFile = MaterialContent(
        id: 'm6',
        meetingId: 'meet_1',
        classId: 'c1',
        title: 'Materi Tanpa File',
        content: [{'insert': '\n'}],
        updatedBy: 'u1',
      );
      expect(matNoFile.resolvedFileName, equals('Dokumen'));
    });
  });

  group('3. MaterialTypeBottomSheet Widget Tests', () {
    testWidgets('Menampilkan 2 opsi jenis materi dan mengembalikan pilihan', (tester) async {
      String? selected;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                selected = await showMaterialTypeBottomSheet(ctx);
              },
              child: const Text('Buka Sheet'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka Sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Jenis Materi'), findsOneWidget);
      expect(find.text('Artikel & Catatan'), findsOneWidget);
      expect(find.text('Lampiran Dokumen'), findsOneWidget);

      // Pilih Lampiran Dokumen
      await tester.tap(find.byKey(const Key('material_type_document_btn')));
      await tester.pumpAndSettle();

      expect(selected, equals('document'));
    });
  });

  group('4. MaterialEditorScreen Tipe Dokumen Widget Tests', () {
    testWidgets('Editor tipe document menyembunyikan Quill toolbar dan menampilkan form dokumen', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const MaterialEditorScreen(
            materiId: 'new',
            materialType: 'document',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Quill Toolbar tidak ada
      expect(find.byType(QuillSimpleToolbar), findsNothing);
      expect(find.text('Template'), findsNothing);

      // Form Dokumen tersedia
      expect(find.text('Judul Dokumen'), findsOneWidget);
      expect(find.text('Instruksi / Catatan Tambahan (Opsional)'), findsOneWidget);
      expect(find.text('Unggah Berkas Dokumen'), findsOneWidget);
    });

    testWidgets('Menyimpan materi dokumen baru menyimpan Delta instruksi dan metadata berkas', (tester) async {
      final mockRepo = MockMaterialRepoForSplitTest();
      final fakeDoc = FakePlatformFile(name: 'Panduan.pdf', fakeSize: 1024 * 1024);
      final mockUpload = MockCloudinaryServiceForTest(
        docToReturn: fakeDoc,
        resultToReturn: const CloudinaryUploadResult(
          secureUrl: 'https://res.cloudinary.com/farlean/panduan.pdf',
          fileName: 'Panduan.pdf',
          sizeBytes: 1024 * 1024,
        ),
      );

      await tester.pumpWidget(
        _wrap(
          MaterialEditorScreen(
            materiId: 'new',
            materialType: 'document',
            materialRepository: mockRepo,
            cloudinaryUploadService: mockUpload,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Isi Judul Dokumen
      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'Panduan Kuliah');
      await tester.pumpAndSettle();

      // Isi Instruksi
      final instructionsField = find.byType(TextField).at(1);
      await tester.enterText(instructionsField, 'Harap dibaca.');
      await tester.pumpAndSettle();

      // Ketuk area upload
      await tester.tap(find.text('Unggah Berkas Dokumen'));
      await tester.pumpAndSettle();

      expect(mockUpload.uploadCallCount, equals(1));
      expect(find.text('Panduan.pdf'), findsOneWidget);

      // Simpan
      await tester.tap(find.text('Publikasikan'));
      await tester.pumpAndSettle();

      expect(mockRepo.lastCreated, isNotNull);
      expect(mockRepo.lastCreated!.type, equals('document'));
      expect(mockRepo.lastCreated!.title, equals('Panduan Kuliah'));
      expect(mockRepo.lastCreated!.fileName, equals('Panduan.pdf'));
      expect(mockRepo.lastCreated!.fileSize, equals(1024 * 1024));
      expect(mockRepo.lastCreated!.plainTextInstructions, equals('Harap dibaca.'));
    });

    testWidgets('Detail #1: Mengedit dokumen existing tanpa upload ulang berkas mempertahankan metadata berkas', (tester) async {
      final mockRepo = MockMaterialRepoForSplitTest();
      final existingDoc = MaterialContent(
        id: 'doc_existing',
        meetingId: 'meet_01',
        classId: 'class_01',
        title: 'Dokumen Lama',
        type: 'document',
        fileName: 'Berkas_Lama.docx',
        fileSize: 500000,
        content: [
          {'insert': 'Catatan lama.\n'}
        ],
        attachments: const ['https://res.cloudinary.com/farlean/berkas.docx#name=Berkas_Lama.docx&size=500000'],
        updatedBy: 'u1',
      );

      await tester.pumpWidget(
        _wrap(
          MaterialEditorScreen(
            materiId: 'doc_existing',
            initialMaterial: existingDoc,
            materialRepository: mockRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hanya ubah judul
      final titleField = find.widgetWithText(TextField, 'Dokumen Lama');
      await tester.enterText(titleField, 'Dokumen Baru Diedit');
      await tester.pumpAndSettle();

      // Simpan
      await tester.tap(find.text('Publikasikan'));
      await tester.pumpAndSettle();

      expect(mockRepo.lastUpdated, isNotNull);
      expect(mockRepo.lastUpdated!.title, equals('Dokumen Baru Diedit'));
      expect(mockRepo.lastUpdated!.fileName, equals('Berkas_Lama.docx'));
      expect(mockRepo.lastUpdated!.fileSize, equals(500000));
      expect(mockRepo.lastUpdated!.plainTextInstructions, equals('Catatan lama.'));
    });
  });

  group('5. MaterialReaderScreen Tipe Dokumen vs Artikel Widget Tests', () {
    testWidgets('Reader dokumen menampilkan kartu dokumen & catatan dan menyembunyikan canvas Quill & PDF Export', (tester) async {
      final docMaterial = MaterialContent(
        id: 'doc_1',
        meetingId: 'meet_1',
        classId: 'class_1',
        title: 'Modul Struktur Data',
        type: 'document',
        fileName: 'Modul_Struktur_Data.pdf',
        fileSize: 1024 * 1024 * 2,
        content: [
          {'insert': 'Baca bab 1 sampai 3 sebelum pertemuan tatap muka.\n'}
        ],
        attachments: ['https://res.cloudinary.com/farlean/modul.pdf#name=Modul_Struktur_Data.pdf&size=2097152'],
        updatedBy: 'u1',
      );

      final repo = MockMaterialRepoForSplitTest();
      repo.storage['doc_1'] = docMaterial;

      await tester.pumpWidget(
        _wrap(
          MaterialReaderScreen(
            materiId: 'doc_1',
            materialRepository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tidak ada canvas Quill Editor
      expect(find.byType(QuillEditor), findsNothing);
      // Tombol Export PDF Quill di AppBar disembunyikan
      expect(find.byTooltip('Unduh Materi sebagai PDF'), findsNothing);

      // Kartu catatan pengajar tampil
      expect(find.text('Catatan Pengajar'), findsOneWidget);
      expect(find.text('Baca bab 1 sampai 3 sebelum pertemuan tatap muka.'), findsOneWidget);

      // Kartu dokumen utama tampil
      expect(find.text('Modul_Struktur_Data.pdf'), findsOneWidget);
      expect(find.text('2.0 MB'), findsOneWidget);
      expect(find.text('Buka'), findsOneWidget);
      expect(find.text('Unduh PDF'), findsOneWidget);
    });
  });
}
