import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart' show OpenResult, ResultType;
import 'package:url_launcher/url_launcher.dart';
import 'cloudinary_upload_service.dart';
import 'file_download_io_stub.dart'
    if (dart.library.io) 'file_download_io_native.dart' as io_helper;

class DownloadResult {
  final bool success;
  final String? filePath;
  final String? fileName;
  final int totalBytes;
  final String? errorMessage;
  final bool downloadedInBrowser;

  const DownloadResult({
    required this.success,
    this.filePath,
    this.fileName,
    this.totalBytes = 0,
    this.errorMessage,
    this.downloadedInBrowser = false,
  });
}

class FileDownloadService {
  final http.Client _httpClient;
  final FlutterLocalNotificationsPlugin? _notificationsPlugin;
  final bool enableNotifications;
  bool _isNotificationInitialized = false;

  static const String channelId = 'farlean_downloads';
  static const String channelName = 'Unduhan Berkas';
  static const String channelDesc = 'Notifikasi progres unduhan materi pembelajaran';

  FileDownloadService({
    http.Client? httpClient,
    FlutterLocalNotificationsPlugin? notificationsPlugin,
    this.enableNotifications = true,
  })  : _httpClient = httpClient ?? http.Client(),
        _notificationsPlugin = notificationsPlugin ?? (enableNotifications && !kIsWeb ? FlutterLocalNotificationsPlugin() : null);

  /// Inisialisasi notifikasi lokal satu kali
  Future<void> initNotifications() async {
    if (!enableNotifications || _isNotificationInitialized || _notificationsPlugin == null || kIsWeb) return;

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) async {
          final path = response.payload;
          if (path != null && path.isNotEmpty) {
            await openDownloadedFile(path);
          }
        },
      );

      _isNotificationInitialized = true;
    } catch (e) {
      debugPrint('FileDownloadService: Gagal inisialisasi notifikasi: $e');
    }
  }

  /// Membuka berkas yang telah diunduh dengan aplikasi bawaan perangkat
  static Future<OpenResult> openDownloadedFile(String filePath) async {
    if (kIsWeb) {
      return OpenResult(
        type: ResultType.error,
        message: 'Membuka berkas lokal tidak didukung di browser',
      );
    }
    return io_helper.openLocalFile(filePath);
  }

  /// Mengunduh berkas dengan notifikasi progres lokal dan proteksi aturan keamanan
  Future<DownloadResult> downloadFile({
    required String rawUrl,
    required String targetFileName,
    void Function(int receivedBytes, int totalBytes, double? progressPercent)? onProgress,
  }) async {
    await initNotifications();

    final cleanUrl = CloudinaryUploadService.getCleanUrl(rawUrl);
    final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    int lastNotificationTime = 0;

    try {
      final uri = Uri.parse(cleanUrl);
      http.StreamedResponse response;

      try {
        final request = http.Request('GET', uri);
        response = await _httpClient.send(request);
      } on http.ClientException catch (e) {
        if (kIsWeb && (uri.scheme == 'http' || uri.scheme == 'https')) {
          final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (launched) {
            onProgress?.call(0, 0, 100.0);
            return DownloadResult(
              success: true,
              fileName: targetFileName,
              totalBytes: 0,
              downloadedInBrowser: true,
            );
          }
        }
        return DownloadResult(
          success: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Server merespons status ${response.statusCode}');
      }

      final saveResult = await io_helper.saveStreamedDownload(
        response: response,
        uri: uri,
        targetFileName: targetFileName,
        onProgress: onProgress,
        onProgressThrottle: (receivedBytes, totalBytes) {
          // Aturan 2: Throttling notifikasi status bar maksimal 1x setiap 500ms
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - lastNotificationTime >= 500) {
            lastNotificationTime = now;
            _showProgressNotification(
              id: notificationId,
              fileName: targetFileName,
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
            );
          }
        },
        onComplete: (filePath) async {
          await _showCompletedNotification(
            id: notificationId,
            fileName: targetFileName,
            filePath: filePath,
          );
        },
      );

      if (!saveResult.success) {
        _cancelNotification(notificationId);
        return DownloadResult(
          success: false,
          errorMessage: saveResult.errorMessage ?? 'Gagal menyimpan berkas',
        );
      }

      return DownloadResult(
        success: true,
        filePath: saveResult.filePath,
        fileName: targetFileName,
        totalBytes: saveResult.totalBytes,
        downloadedInBrowser: kIsWeb,
      );
    } catch (e) {
      _cancelNotification(notificationId);

      return DownloadResult(
        success: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void _showProgressNotification({
    required int id,
    required String fileName,
    required int receivedBytes,
    required int totalBytes,
  }) {
    if (_notificationsPlugin == null || kIsWeb) return;

    final isIndeterminate = totalBytes <= 0;
    final int progress = isIndeterminate ? 0 : ((receivedBytes / totalBytes) * 100).toInt().clamp(0, 100);

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.low,
      priority: Priority.low,
      onlyAlertOnce: true,
      showProgress: true,
      maxProgress: 100,
      progress: progress,
      indeterminate: isIndeterminate,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(),
    );

    final subtitle = isIndeterminate
        ? '${CloudinaryUploadService.formatFileSize(receivedBytes)} diunduh'
        : '$progress% • ${CloudinaryUploadService.formatFileSize(receivedBytes)} / ${CloudinaryUploadService.formatFileSize(totalBytes)}';

    try {
      _notificationsPlugin.show(
        id,
        'Mengunduh $fileName',
        subtitle,
        details,
      );
    } catch (_) {}
  }

  Future<void> _showCompletedNotification({
    required int id,
    required String fileName,
    required String filePath,
  }) async {
    if (!enableNotifications || _notificationsPlugin == null || kIsWeb) return;

    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      onlyAlertOnce: false,
      showProgress: false,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    try {
      await _notificationsPlugin.show(
        id,
        'Unduhan Selesai',
        '$fileName tersimpan di folder Download. Ketuk untuk membuka.',
        details,
        payload: filePath,
      );
    } catch (_) {}
  }

  void _cancelNotification(int id) {
    if (_notificationsPlugin == null || kIsWeb) return;
    try {
      _notificationsPlugin.cancel(id);
    } catch (_) {}
  }
}
