import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/cloudinary_upload_service.dart';
import 'content_status.dart';
import 'delta_sanitizer.dart';

class MaterialContent {
  final String id;
  final String meetingId;
  final String classId;
  final String title;
  final dynamic content; // Delta JSON Ops
  final String format; // 'delta'
  final List<String> attachments;
  final String type; // 'article' | 'document'
  final int? fileSize; // 'file_size' (dalam bytes)
  final String? fileName; // 'file_name'
  final String? mimeType; // 'mime_type'
  final String? publicId; // 'public_id'
  final int version;
  final ContentStatus status;
  final String updatedBy;
  final DateTime? updatedAt;

  const MaterialContent({
    required this.id,
    required this.meetingId,
    required this.classId,
    required this.title,
    required this.content,
    this.format = 'delta',
    this.attachments = const [],
    this.type = 'article',
    this.fileSize,
    this.fileName,
    this.mimeType,
    this.publicId,
    this.version = 1,
    this.status = ContentStatus.draft,
    required this.updatedBy,
    this.updatedAt,
  });

  bool get isDocument => type == 'document';
  bool get isArticle => type == 'article';

  /// Mengembalikan nama berkas yang aman tanpa string 'null'
  String get resolvedFileName {
    if (fileName != null && fileName!.trim().isNotEmpty) {
      return fileName!.trim();
    }
    if (attachments.isNotEmpty) {
      final parsed = CloudinaryUploadResult.parseEncodedUrl(attachments.first);
      final pName = parsed['fileName'] as String?;
      if (pName != null && pName.trim().isNotEmpty && pName != 'lampiran') {
        return pName.trim();
      }
      try {
        final uri = Uri.parse(parsed['url'] as String);
        if (uri.pathSegments.isNotEmpty) {
          return Uri.decodeComponent(uri.pathSegments.last);
        }
      } catch (_) {}
    }
    return 'Dokumen';
  }

  /// Mengembalikan ukuran berkas valid atau null
  int? get resolvedFileSize {
    if (fileSize != null && fileSize! > 0) return fileSize;
    if (attachments.isNotEmpty) {
      final parsed = CloudinaryUploadResult.parseEncodedUrl(attachments.first);
      final size = parsed['sizeBytes'] as int?;
      if (size != null && size > 0) return size;
    }
    return null;
  }

  /// Mengambil teks instruksi murni tanpa baris legacy '📎 Lampiran: ...'
  String get plainTextInstructions {
    if (content is List) {
      final buffer = StringBuffer();
      for (final op in content as List) {
        if (op is Map && op['insert'] is String) {
          buffer.write(op['insert'] as String);
        }
      }
      final rawText = buffer.toString();
      final legacyPattern = RegExp(r'^📎\s*Lampiran:.*$', multiLine: true);
      final cleaned = rawText.replaceAll(legacyPattern, '').trim();
      return cleaned;
    }
    return '';
  }

  /// Heuristik 4 langkah untuk menentukan tipe data lama (backward compatibility)
  static String _resolveType(Map<String, dynamic> map, List<String> attachments) {
    final rawType = map['type'] as String?;
    if (rawType != null && rawType.trim().isNotEmpty) {
      return rawType.trim();
    }

    if (attachments.isEmpty) {
      return 'article';
    }

    // Heuristik mendalam untuk materi lama (type == null && attachments.isNotEmpty)
    final rawContent = map['content'];
    if (rawContent is List) {
      bool hasRichFormatting = false;
      final textBuffer = StringBuffer();

      for (final op in rawContent) {
        if (op is Map) {
          final insert = op['insert'];
          final attrs = op['attributes'];

          // 1. Cek Embed (gambar/video)
          if (insert is Map) {
            hasRichFormatting = true;
            break;
          }

          if (insert is String) {
            // Abaikan baris injeksi legacy "📎 Lampiran: ..."
            if (insert.trim().startsWith('📎 Lampiran:') || insert.trim().startsWith('📎')) {
              continue;
            }
            textBuffer.write(insert);
          }

          // 2. Cek formatting selain link lampiran
          if (attrs is Map) {
            for (final key in attrs.keys) {
              if (key != 'link') {
                hasRichFormatting = true;
                break;
              }
            }
          }
        }
        if (hasRichFormatting) break;
      }

      final cleanText = textBuffer.toString().trim();
      // 3. Jika ada formatting kaya atau teks substansial selain lampiran (>= 100 karakter)
      if (hasRichFormatting || cleanText.length >= 100) {
        return 'article';
      }
    }

    // 4. Jika Delta hanya berisi \n atau semata-mata baris lampiran 📎 Lampiran:..., tetapkan sebagai dokumen
    return 'document';
  }

  factory MaterialContent.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MaterialContent.fromMap(doc.data() ?? {}, id: doc.id);
  }

  factory MaterialContent.fromMap(Map<String, dynamic> map, {required String id}) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    final rawAttachments = map['attachments'];
    final List<String> parsedAttachments = [];
    if (rawAttachments is List) {
      for (final a in rawAttachments) {
        if (a != null) parsedAttachments.add(a.toString());
      }
    }

    final resolvedType = _resolveType(map, parsedAttachments);
    int? resolvedSize = (map['file_size'] as num?)?.toInt();
    String? resolvedName = map['file_name'] as String?;
    String? resolvedMime = map['mime_type'] as String?;
    String? resolvedPublicId = map['public_id'] as String?;

    if (parsedAttachments.isNotEmpty && (resolvedSize == null || resolvedName == null)) {
      final parsed = CloudinaryUploadResult.parseEncodedUrl(parsedAttachments.first);
      resolvedName ??= parsed['fileName'] as String?;
      resolvedSize ??= parsed['sizeBytes'] as int?;
    }

    return MaterialContent(
      id: id,
      meetingId: map['meeting_id'] as String? ?? '',
      classId: map['class_id'] as String? ?? '',
      title: map['title'] as String? ?? 'Materi Baru',
      content: map['content'] ?? [
        {'insert': '\n'}
      ],
      format: map['format'] as String? ?? 'delta',
      attachments: parsedAttachments,
      type: resolvedType,
      fileSize: resolvedSize,
      fileName: resolvedName,
      mimeType: resolvedMime,
      publicId: resolvedPublicId,
      version: (map['version'] as num?)?.toInt() ?? 1,
      status: ContentStatus.fromString(map['status'] as String?),
      updatedBy: map['updated_by'] as String? ?? '',
      updatedAt: parseDate(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap() {
    // Validasi sanitasi sebelum serialisasi
    DeltaSanitizer.sanitizeOrThrow(content);

    return {
      'meeting_id': meetingId,
      'class_id': classId,
      'title': title,
      'content': content,
      'format': format,
      'attachments': attachments,
      'type': type,
      if (fileSize != null) 'file_size': fileSize,
      if (fileName != null && fileName!.isNotEmpty) 'file_name': fileName,
      if (mimeType != null && mimeType!.isNotEmpty) 'mime_type': mimeType,
      if (publicId != null && publicId!.isNotEmpty) 'public_id': publicId,
      'version': version,
      'status': status.value,
      'updated_by': updatedBy,
      'updated_at': updatedAt != null
          ? Timestamp.fromDate(updatedAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  MaterialContent copyWith({
    String? title,
    dynamic content,
    List<String>? attachments,
    String? type,
    int? fileSize,
    String? fileName,
    String? mimeType,
    String? publicId,
    int? version,
    ContentStatus? status,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return MaterialContent(
      id: id,
      meetingId: meetingId,
      classId: classId,
      title: title ?? this.title,
      content: content ?? this.content,
      format: format,
      attachments: attachments ?? this.attachments,
      type: type ?? this.type,
      fileSize: fileSize ?? this.fileSize,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      publicId: publicId ?? this.publicId,
      version: version ?? this.version,
      status: status ?? this.status,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
