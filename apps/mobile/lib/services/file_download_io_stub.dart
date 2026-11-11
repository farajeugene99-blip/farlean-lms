import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart' show OpenResult, ResultType;

Future<OpenResult> openLocalFile(String filePath) async {
  return OpenResult(
    type: ResultType.error,
    message: 'Membuka berkas lokal tidak didukung di browser',
  );
}

String _inferMimeType(String fileName, String? contentTypeHeader) {
  if (contentTypeHeader != null && contentTypeHeader.trim().isNotEmpty) {
    final cleanHeader = contentTypeHeader.split(';').first.trim().toLowerCase();
    if (cleanHeader.contains('/')) {
      return cleanHeader;
    }
  }
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.zip')) return 'application/zip';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.mp4')) return 'video/mp4';
  return 'application/octet-stream';
}

String _ensureValidWebFileName(
  String targetFileName,
  Uri uri,
  String? contentTypeHeader,
) {
  var sanitized = targetFileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  while (sanitized.endsWith('.')) {
    sanitized = sanitized.substring(0, sanitized.length - 1).trim();
  }
  if (sanitized.isEmpty) {
    sanitized = 'dokumen_unduhan';
  }

  final dotIndex = sanitized.lastIndexOf('.');
  if (dotIndex > 0 && dotIndex < sanitized.length - 1) {
    return sanitized;
  }

  if (uri.pathSegments.isNotEmpty) {
    final lastSeg = uri.pathSegments.last;
    final segDot = lastSeg.lastIndexOf('.');
    if (segDot > 0 && segDot < lastSeg.length - 1) {
      final ext = lastSeg.substring(segDot).toLowerCase();
      if (RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(ext)) {
        return '$sanitized$ext';
      }
    }
  }

  final ct = (contentTypeHeader ?? '').split(';').first.trim().toLowerCase();
  if (ct == 'application/pdf') return '$sanitized.pdf';
  if (ct == 'application/zip') return '$sanitized.zip';
  if (ct == 'image/png') return '$sanitized.png';
  if (ct == 'image/jpeg') return '$sanitized.jpg';
  if (ct == 'application/msword') return '$sanitized.doc';
  if (ct == 'application/vnd.openxmlformats-officedocument.wordprocessingml.document') {
    return '$sanitized.docx';
  }
  return '$sanitized.pdf';
}

Future<({bool success, String? filePath, int totalBytes, String? errorMessage})> saveStreamedDownload({
  required http.StreamedResponse response,
  required Uri uri,
  required String targetFileName,
  required void Function(int receivedBytes, int totalBytes, double? progressPercent)? onProgress,
  required void Function(int receivedBytes, int totalBytes) onProgressThrottle,
  required Future<void> Function(String filePath) onComplete,
}) async {
  try {
    final totalBytes = response.contentLength ?? -1;
    final bytesBuilder = BytesBuilder(copy: false);
    int receivedBytes = 0;

    await for (final chunk in response.stream) {
      bytesBuilder.add(chunk);
      receivedBytes += chunk.length;

      final double? percent;
      if (totalBytes > 0) {
        final calculated = (receivedBytes / totalBytes) * 100.0;
        percent = calculated.clamp(0.0, 100.0);
      } else {
        percent = null;
      }

      onProgress?.call(receivedBytes, totalBytes, percent);
    }

    onProgress?.call(receivedBytes, totalBytes, 100.0);

    final bytes = bytesBuilder.takeBytes();
    if (bytes.isEmpty) {
      return (
        success: false,
        filePath: null,
        totalBytes: 0,
        errorMessage: 'Berkas unduhan kosong.',
      );
    }

    final contentType = response.headers['content-type'];
    final safeFileName = _ensureValidWebFileName(targetFileName, uri, contentType);
    final mimeType = _inferMimeType(safeFileName, contentType);

    await FilePicker.saveFile(
      fileName: safeFileName,
      bytes: bytes,
      mimeType: mimeType,
    );

    return (
      success: true,
      filePath: null,
      totalBytes: receivedBytes,
      errorMessage: null,
    );
  } catch (e) {
    return (
      success: false,
      filePath: null,
      totalBytes: 0,
      errorMessage: e.toString().replaceFirst('Exception: ', ''),
    );
  }
}
