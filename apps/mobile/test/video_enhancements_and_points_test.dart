import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/l10n/generated/app_localizations.dart';
import 'package:mobile/models/video_item.dart';
import 'package:mobile/models/video_note.dart';
import 'package:mobile/presentation/video/video_player_screen.dart';
import 'package:mobile/repositories/video_repository.dart';
import 'package:mobile/services/grade_service.dart';
import 'package:mobile/services/video_notes_service.dart';
import 'package:mobile/services/youtube_oembed_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVideoRepository extends VideoRepository {
  final VideoItem video;
  _FakeVideoRepository(this.video);

  @override
  Future<VideoItem?> getVideo(String videoId) async => video;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Kasus 1: GradeResult Correct Count & Scoring Logic', () {
    test('GradeResult parsing from JSON computes correctCount and totalQuestions properly', () {
      // Skenario 35 soal, masing-masing 10 poin, benar 35
      final jsonPerfect = {
        'success': true,
        'attemptId': 'att_123',
        'score': 100.0,
        'pointsEarned': 350,
        'totalPoints': 350,
        'correctCount': 35,
        'totalQuestions': 35,
        'status': 'graded',
        'message': 'Kuis berhasil dinilai.',
      };

      final resultPerfect = GradeResult.fromJson(jsonPerfect);
      expect(resultPerfect.correctCount, equals(35));
      expect(resultPerfect.totalQuestions, equals(35));
      expect(resultPerfect.score, equals(100.0));

      // Skenario fallback jika backend versi lama belum mengirim correctCount eksplisit
      final jsonLegacy = {
        'success': true,
        'attemptId': 'att_124',
        'score': 80.0,
        'pointsEarned': 280,
        'totalPoints': 350,
        'status': 'graded',
      };

      final resultLegacy = GradeResult.fromJson(jsonLegacy);
      expect(resultLegacy.correctCount, equals(28));
      expect(resultLegacy.totalQuestions, equals(35));
      expect(resultLegacy.score, equals(80.0));
    });
  });

  group('Kasus 2: VideoNotesService Unit Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Notes are saved, retrieved, and sorted by timestamp ascending', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = VideoNotesService(prefs: prefs);

      final note1 = VideoNote(
        id: '1',
        timestampSeconds: 150, // 02:30
        text: 'Konfigurasi IP',
        createdAt: DateTime.now(),
      );
      final note2 = VideoNote(
        id: '2',
        timestampSeconds: 45, // 00:45
        text: 'Topologi Jaringan',
        createdAt: DateTime.now(),
      );

      await service.addNote(userId: 'u1', videoId: 'v1', note: note1);
      await service.addNote(userId: 'u1', videoId: 'v1', note: note2);

      final loaded = await service.getNotes(userId: 'u1', videoId: 'v1');
      expect(loaded.length, equals(2));
      expect(loaded.first.text, equals('Topologi Jaringan'));
      expect(loaded.first.formattedTimestamp, equals('00:45'));
      expect(loaded.last.text, equals('Konfigurasi IP'));
      expect(loaded.last.formattedTimestamp, equals('02:30'));

      // Delete note
      await service.deleteNote(userId: 'u1', videoId: 'v1', noteId: '2');
      final remaining = await service.getNotes(userId: 'u1', videoId: 'v1');
      expect(remaining.length, equals(1));
      expect(remaining.first.id, equals('1'));
    });
  });

  group('Kasus 2: YoutubeOembedService Unit Tests', () {
    test('YoutubeOembedService returns null safely on empty or invalid URL', () async {
      final oembed = YoutubeOembedService();
      expect(await oembed.fetchVideoTitle(''), isNull);
      expect(await oembed.fetchVideoTitle('   '), isNull);
    });
  });

  group('Kasus 2: VideoPlayerScreen Enhanced UI & Controls Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('YouTube Video renders Deep Link action button, controls toolbar, and Notes section', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final notesService = VideoNotesService(prefs: prefs);

      const testVideo = VideoItem(
        id: 'vid_yt_1',
        meetingId: 'meet_1',
        classId: 'cls_1',
        title: 'CCNA Lab 007: Inter-VLAN Routing',
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        provider: VideoProvider.youtube,
        description: 'Materi konfigurasi router on a stick',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: VideoPlayerScreen(
            videoId: 'vid_yt_1',
            initialVideo: testVideo,
            videoRepository: _FakeVideoRepository(testVideo),
            videoNotesService: notesService,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. Verifikasi Deep Link ke aplikasi YouTube native
      expect(find.text('Buka di Aplikasi YouTube'), findsOneWidget);
      expect(find.text('Mendukung resolusi HD, terjemahan otomatis, dan tampilan penuh'), findsOneWidget);

      // 2. Verifikasi Toolbar Kontrol Native
      expect(find.byIcon(Icons.play_circle_fill_rounded), findsOneWidget);
      expect(find.byIcon(Icons.replay_10_rounded), findsOneWidget);
      expect(find.byIcon(Icons.forward_10_rounded), findsOneWidget);
      expect(find.text('Pinch Zoom (1x)'), findsOneWidget);

      // 3. Verifikasi Seksi Catatan Waktu
      expect(find.text('Catatan Waktu Saya'), findsOneWidget);
      expect(find.textContaining('Tandai Detik Ini'), findsOneWidget);
      expect(find.text('Belum ada catatan. Tandai detik video penting untuk dipelajari kembali.'), findsOneWidget);
    });

    testWidgets('Cloudinary MP4 video does NOT render YouTube deep link and renders direct source url', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final notesService = VideoNotesService(prefs: prefs);

      const testVideo = VideoItem(
        id: 'vid_cloud_1',
        meetingId: 'meet_1',
        classId: 'cls_1',
        title: 'Video Kuliah Direct',
        url: 'https://res.cloudinary.com/demo/video/upload/sample.mp4',
        provider: VideoProvider.cloudinary,
        description: 'Materi kuliah rekaman',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: VideoPlayerScreen(
            videoId: 'vid_cloud_1',
            initialVideo: testVideo,
            videoRepository: _FakeVideoRepository(testVideo),
            videoNotesService: notesService,
          ),
        ),
      );

      await tester.pump();

      // Deep link YouTube TIDAK boleh muncul pada video Cloudinary
      expect(find.text('Buka di Aplikasi YouTube'), findsNothing);
      expect(find.textContaining('URL Sumber: https://res.cloudinary.com/demo/video/upload/sample.mp4'), findsOneWidget);
    });
  });
}
