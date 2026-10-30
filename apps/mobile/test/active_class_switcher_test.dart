import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/classroom.dart';
import 'package:mobile/presentation/main/main_shell.dart';
import 'package:mobile/presentation/main/widgets/active_class_switcher.dart';
import 'package:mobile/repositories/class_repository.dart';
import 'package:mobile/services/class_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeClassRepo extends ClassRepository {
  final Map<String, List<Classroom>> data;
  _FakeClassRepo(this.data);

  @override
  Future<Map<String, List<Classroom>>> getMyClasses() async => data;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MainShell.activeClassId = null;
  });

  Widget buildHarness({required ClassProvider classProvider}) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ChangeNotifierProvider<ClassProvider>.value(
          value: classProvider,
          child: const ActiveClassSwitcher(),
        ),
      ),
    );
  }

  group('ActiveClassSwitcher Widget Tests (Fase 2)', () {
    testWidgets('1. Menampilkan empty state ketika pengguna belum memiliki kelas', (tester) async {
      final repo = _FakeClassRepo({'owned': [], 'joined': []});
      final provider = ClassProvider(classRepository: repo);
      await provider.loadClasses();

      await tester.pumpWidget(buildHarness(classProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Belum Ada Kelas Aktif'), findsOneWidget);
      expect(find.text('Gabung ke kelas untuk memulai pembelajaran.'), findsOneWidget);
      expect(find.text('Gabung'), findsOneWidget);
    });

    testWidgets('2. Menampilkan banner peringatan ketika kelas masih menunggu persetujuan', (tester) async {
      const pendingClass = Classroom(
        id: 'c_pending',
        name: 'Algoritma Lanjut',
        teacherId: 'guru_1',
        membershipStatus: 'pending',
      );
      final repo = _FakeClassRepo({'owned': [], 'joined': [pendingClass]});
      final provider = ClassProvider(classRepository: repo);
      await provider.loadClasses();

      await tester.pumpWidget(buildHarness(classProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Pendaftaran kelas Anda sedang menunggu persetujuan pengajar.'), findsOneWidget);
      expect(find.text('Belum Ada Kelas Aktif'), findsNothing);
    });

    testWidgets('3. Otomatis memilih kelas tunggal dan tidak menampilkan tombol Ganti', (tester) async {
      const singleClass = Classroom(
        id: 'c_single',
        name: 'Basis Data Terdistribusi',
        code: 'BD101',
        teacherId: 'guru_1',
        membershipStatus: 'active',
      );
      final repo = _FakeClassRepo({'owned': [], 'joined': [singleClass]});
      final provider = ClassProvider(classRepository: repo);
      await provider.loadClasses();

      expect(provider.selectedClassId, equals('c_single'));

      await tester.pumpWidget(buildHarness(classProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('KELAS AKTIF'), findsOneWidget);
      expect(find.text('Basis Data Terdistribusi'), findsOneWidget);
      expect(find.text('BD101'), findsOneWidget);
      expect(find.text('Ganti'), findsNothing);
    });

    testWidgets('4. Menampilkan tombol Ganti saat memiliki multi-kelas dan dapat berpindah kelas', (tester) async {
      const classA = Classroom(
        id: 'class_a',
        name: 'Pemrograman Web',
        code: 'WEB202',
        teacherId: 'teacher_1',
      );
      const classB = Classroom(
        id: 'class_b',
        name: 'Kecerdasan Buatan',
        code: 'AI303',
        teacherId: 'teacher_2',
        membershipStatus: 'active',
      );

      final repo = _FakeClassRepo({
        'owned': [classA],
        'joined': [classB],
      });
      final provider = ClassProvider(classRepository: repo);
      await provider.loadClasses();
      await provider.selectClass('class_a');

      await tester.pumpWidget(buildHarness(classProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Pemrograman Web'), findsOneWidget);
      expect(find.text('Ganti'), findsOneWidget);

      // Ketuk tombol Ganti untuk membuka bottom sheet
      await tester.tap(find.text('Ganti'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Kelas Aktif'), findsOneWidget);
      expect(find.text('Pemrograman Web'), findsNWidgets(2)); // Card utama + item di bottom sheet
      expect(find.text('Kecerdasan Buatan'), findsOneWidget);

      // Pilih Kelas B
      await tester.tap(find.text('Kecerdasan Buatan'));
      await tester.pumpAndSettle();

      // Verifikasi state provider dan MainShell.activeClassId terbarui
      expect(provider.selectedClassId, equals('class_b'));
      expect(MainShell.activeClassId, equals('class_b'));
      expect(find.text('Kecerdasan Buatan'), findsOneWidget);
    });
  });
}
