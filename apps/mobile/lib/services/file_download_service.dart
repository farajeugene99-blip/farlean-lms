import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'cloudinary_upload_service.dart';

class DownloadResult {
  final bool success;
  final String? filePath;
  final String? fileName;
  final int totalBytes;
  final String? errorMessage;

  const DownloadResult({
    required this.success,
    this.filePath,
    this.fileName,
    this.totalBytes = 0,
    this.errorMessage,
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
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await OpenFilex.open(filePath);
      }
    } catch (e) {
      debugPrint('FileDownloadService: Gagal membuka berkas: $e');
    }
    return OpenResult(
      type: ResultType.fileNotFound,
      message: 'Berkas tidak ditemukan',
    );
  }

  /// Menentukan nama berkas yang aman dan unik di direktori tujuan
  File _resolveUniqueFile(Directory dir, String fileName) {
    var sanitizedName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (sanitizedName.isEmpty) sanitizedName = 'dokumen_unduhan';

    var candidate = File('${dir.path}/$sanitizedName');
    if (!candidate.existsSync()) return candidate;

    final dotIndex = sanitizedName.lastIndexOf('.');
    final nameWithoutExt = dotIndex != -1 ? sanitizedName.substring(0, dotIndex) : sanitizedName;
    final ext = dotIndex != -1 ? sanitizedName.substring(dotIndex) : '';

    var counter = 1;
    while (candidate.existsSync()) {
      candidate = File('${dir.path}/$nameWithoutExt ($counter)$ext');
      counter++;
    }
    return candidate;
  }

  /// Mendapatkan direktori target penyimpanan dengan fallback bertingkat
  Future<Directory> _getPrimaryDownloadDirectory() async {
    if (!kIsWeb && Platform.isAndroid) {
      final publicDir = Directory('/storage/emulated/0/Download');
      try {
        if (publicDir.existsSync()) {
          // Uji izin tulis direktori publik Android
          final testPath = '${publicDir.path}/.test_perm_${DateTime.now().millisecondsSinceEpoch}';
          final testFile = File(testPath);
          testFile.writeAsStringSync('test');
          testFile.deleteSync();
          return publicDir;
        }
      } catch (_) {
        // Fallback jika Scoped Storage menolak akses langsung
      }
    }

    try {
      final downloadsDir = await getDownloadsDirectory();
      if (downloadsDir != null && downloadsDir.existsSync()) {
        return downloadsDir;
      }
    } catch (_) {}

    try {
      if (!kIsWeb && Platform.isAndroid) {
        final externalDirs = await getExternalStorageDirectories(type: StorageDirectory.downloads);
        if (externalDirs != null && externalDirs.isNotEmpty && externalDirs.first.existsSync()) {
          return externalDirs.first;
        }
      }
    } catch (_) {}

    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      return appDocDir;
    } catch (_) {}

    return Directory.systemTemp;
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
    IOSink? fileSink;
    File? destinationFile;

    try {
      final uri = Uri.parse(cleanUrl);
      final request = http.Request('GET', uri);
      final response = await _httpClient.send(request);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Server merespons status ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? -1;
      int receivedBytes = 0;

      // Resolusi direktori & berkas target
      var targetDir = await _getPrimaryDownloadDirectory();
      destinationFile = _resolveUniqueFile(targetDir, targetFileName);

      try {
        fileSink = destinationFile.openWrite();
      } catch (_) {
        // Aturan 3: Fallback Scoped Storage Android 11+
        Directory fallbackDir;
        try {
          fallbackDir = await getApplicationDocumentsDirectory();
        } catch (_) {
          fallbackDir = Directory.systemTemp;
        }
        destinationFile = _resolveUniqueFile(fallbackDir, targetFileName);
        fileSink = destinationFile.openWrite();
      }

      // Tampilkan notifikasi awal
      _showProgressNotification(
        id: notificationId,
        fileName: targetFileName,
        receivedBytes: 0,
        totalBytes: totalBytes,
      );

      await for (final chunk in response.stream) {
        fileSink.add(chunk);
        receivedBytes += chunk.length;

        // Aturan 1: Pencegahan Crash NaN/Infinity jika totalBytes <= 0
        final double? percent;
        if (totalBytes > 0) {
          final calculated = (receivedBytes / totalBytes) * 100.0;
          percent = calculated.clamp(0.0, 100.0);
        } else {
          percent = null;
        }

        onProgress?.call(receivedBytes, totalBytes, percent);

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
      }

      await fileSink.flush();
      await fileSink.close();
      fileSink = null;

      onProgress?.call(receivedBytes, totalBytes, 100.0);

      // Aturan 2: Jeda singkat 250ms sebelum notifikasi selesai agar tidak kena rate-limit OS
      await Future.delayed(const Duration(milliseconds: 250));

      await _showCompletedNotification(
        id: notificationId,
        fileName: targetFileName,
        filePath: destinationFile.path,
      );

      return DownloadResult(
        success: true,
        filePath: destinationFile.path,
        fileName: targetFileName,
        totalBytes: receivedBytes,
      );
    } catch (e) {
      try {
        await fileSink?.close();
      } catch (_) {}

      if (destinationFile != null && destinationFile.existsSync()) {
        try {
          destinationFile.deleteSync();
        } catch (_) {}
      }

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
      iOS: const DarwinNotificationDetails(),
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
