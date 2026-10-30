import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/presentation/common/hutao_avatar.dart';
import 'package:mobile/presentation/main/main_shell.dart';

void main() {
  group('MainShell PageView & Hutao-AI Navigation Tests (Fase 1)', () {
    testWidgets('1. MainShell merender HutaoAvatar pada tab indeks 2 dengan label Hutao-AI', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MainShell(
            child: Scaffold(body: Text('Dummy Page')),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verifikasi label Hutao-AI ada
      expect(find.text('Hutao-AI'), findsOneWidget);

      // Verifikasi komponen HutaoAvatar ada pada Bottom Navigation
      expect(find.byType(HutaoAvatar), findsOneWidget);

      // Verifikasi tab lainnya tetap ada
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Materi'), findsOneWidget);
      expect(find.text('Diskusi'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
    });

    testWidgets('2. Tab Hutao-AI dalam kondisi inaktif memiliki Opacity ringan', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MainShell(
            child: Scaffold(body: Text('Dummy Page')),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Karena default selectedIndex adalah 0 (Beranda), HutaoAvatar di tab 2 harus dibungkus Opacity(opacity: 0.65)
      final opacityFinder = find.ancestor(
        of: find.byType(HutaoAvatar),
        matching: find.byType(Opacity),
      );
      expect(opacityFinder, findsOneWidget);

      final Opacity opacityWidget = tester.widget(opacityFinder);
      expect(opacityWidget.opacity, equals(0.65));
    });

    testWidgets('3. Responsive Narrow Screen Test (262px, textScale 1.5) pada MainShell dengan Hutao-AI', (tester) async {
      tester.view.physicalSize = const Size(262, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(262, 600),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MainShell(
              child: Scaffold(body: Text('Narrow Screen Body')),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tidak boleh ada exception RenderFlex overflow
      expect(tester.takeException(), isNull);
      expect(find.text('Hutao-AI'), findsOneWidget);
    });
  });
}
