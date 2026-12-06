import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farlean_lms/presentation/landing/web_landing_screen.dart';

void main() {
  Future<void> pumpLandingAtSize(
    WidgetTester tester,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: WebLandingScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('WebLandingScreen renders cleanly on desktop 1440px',
      (WidgetTester tester) async {
    await pumpLandingAtSize(tester, const Size(1440, 900));

    expect(find.text('Farlean LMS'), findsWidgets);
    expect(
      find.text(
        'Kelola Kelas, Presensi QR, dan Evaluasi AI dalam Satu Workspace',
      ),
      findsOneWidget,
    );
    expect(find.text('Untuk Dosen / Pengajar'), findsOneWidget);
    expect(find.text('Untuk Mahasiswa'), findsOneWidget);
    expect(find.text('Manajemen Kelas & Materi'), findsOneWidget);
    expect(find.text('Presensi QR Terverifikasi'), findsOneWidget);
    expect(find.text('Asesmen & Import Aiken'), findsOneWidget);
    expect(find.text('AI Tutor Berbasis Materi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WebLandingScreen renders cleanly on tablet 1024px',
      (WidgetTester tester) async {
    await pumpLandingAtSize(tester, const Size(1024, 768));

    expect(find.text('Mulai Gratis'), findsWidgets);
    expect(find.text('Masuk'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WebLandingScreen renders cleanly on mobile 390px',
      (WidgetTester tester) async {
    await pumpLandingAtSize(tester, const Size(390, 844));

    expect(find.text('Farlean LMS'), findsWidgets);
    expect(find.text('Mulai Gratis'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Interactive Role Switcher toggles between Pengajar and Mahasiswa',
      (WidgetTester tester) async {
    await pumpLandingAtSize(tester, const Size(1440, 900));

    expect(find.text('Buat Kelas & Kode Undangan'), findsOneWidget);
    expect(find.text('Gabung Kelas Cepat dengan Kode'), findsNothing);

    await tester.ensureVisible(find.text('Untuk Mahasiswa'));
    await tester.tap(find.text('Untuk Mahasiswa'));
    await tester.pumpAndSettle();

    expect(find.text('Gabung Kelas Cepat dengan Kode'), findsOneWidget);
    expect(find.text('Buat Kelas & Kode Undangan'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
