import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';

class AttendanceRepository {
  final FirebaseFirestore? _firestore;
  final http.Client _httpClient;

  AttendanceRepository({
    FirebaseFirestore? firestore,
    http.Client? httpClient,
  })  : _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
        _httpClient = httpClient ?? http.Client();

  FirebaseFirestore get _db {
    final db = _firestore;
    if (db == null) throw StateError('FirebaseFirestore belum diinisialisasi.');
    return db;
  }

  /// Mengambil seluruh data absensi untuk satu pertemuan tertentu (khusus Pengajar/Dosen)
  Future<List<AttendanceRecord>> getAttendanceForMeeting(String meetingId) async {
    final firestore = _firestore;
    if (firestore == null) return [];

    try {
      final snap = await firestore
          .collection('attendance')
          .where('meeting_id', isEqualTo: meetingId)
          .get();

      return snap.docs.map((doc) => AttendanceRecord.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Catatan getAttendanceForMeeting: $e');
      rethrow;
    }
  }

  /// Mengambil riwayat absensi pribadi milik mahasiswa di suatu kelas (khusus Mahasiswa)
  Future<List<AttendanceRecord>> getStudentAttendanceForClass({
    required String classId,
    required String studentId,
  }) async {
    final firestore = _firestore;
    if (firestore == null) return [];

    try {
      final snap = await firestore
          .collection('attendance')
          .where('class_id', isEqualTo: classId)
          .where('student_id', isEqualTo: studentId)
          .get();

      return snap.docs.map((doc) => AttendanceRecord.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Catatan getStudentAttendanceForClass: $e');
      rethrow;
    }
  }

  /// Menyimpan absensi massal secara atomik melalui Firestore WriteBatch
  Future<void> saveBatchAttendance({
    required String classId,
    required String meetingId,
    required List<AttendanceRecord> records,
    required String actorUid,
  }) async {
    if (records.isEmpty) return;

    try {
      final batch = _db.batch();
      final now = DateTime.now();

      for (final record in records) {
        final docId = AttendanceRecord.generateId(
          meetingId: meetingId,
          studentId: record.studentId,
        );
        final ref = _db.collection('attendance').doc(docId);

        final data = record.copyWith(
          id: docId,
          classId: classId,
          meetingId: meetingId,
          recordedAt: record.recordedAt ?? now,
          recordedBy: record.recordedBy ?? actorUid,
          updatedAt: now,
          updatedBy: actorUid,
        ).toMap();

        batch.set(ref, data, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      debugPrint('Catatan saveBatchAttendance: $e');
      rethrow;
    }
  }

  /// Membuat sesi QR absensi baru untuk pertemuan tertentu (Dosen / Pengajar)
  Future<AttendanceSession> createAttendanceSession({
    required String classId,
    required String meetingId,
    required String lecturerUid,
    int durationMinutes = 15,
  }) async {
    try {
      final now = DateTime.now();
      final expiresAt = now.add(Duration(minutes: durationMinutes));
      final shortCode = AttendanceSession.generateShortCode();
      final sessionId = 'ses_${now.millisecondsSinceEpoch.toRadixString(16)}_${shortCode.toLowerCase()}';

      final session = AttendanceSession(
        id: sessionId,
        classId: classId,
        meetingId: meetingId,
        sessionCode: shortCode,
        createdBy: lecturerUid,
        createdAt: now,
        expiresAt: expiresAt,
        isActive: true,
      );

      await _db.collection('attendance_sessions').doc(sessionId).set(session.toMap());
      return session;
    } catch (e) {
      debugPrint('Catatan createAttendanceSession: $e');
      rethrow;
    }
  }

  /// Mengakhiri sesi QR absensi secara manual
  Future<void> deactivateAttendanceSession(String sessionId) async {
    try {
      await _db.collection('attendance_sessions').doc(sessionId).update({
        'is_active': false,
      });
    } catch (e) {
      debugPrint('Catatan deactivateAttendanceSession: $e');
      rethrow;
    }
  }

  /// Mengirim pencatatan absensi QR mahasiswa ke Backend Vercel yang terlindungi
  Future<Map<String, dynamic>> submitQrAttendance({
    required String classId,
    required String meetingId,
    String? sessionCode,
    String? sessionId,
    required String idToken,
  }) async {
    final uri = Uri.parse(ApiConfig.attendanceUrl);
    final payload = {
      'classId': classId,
      'meetingId': meetingId,
      if (sessionCode != null && sessionCode.trim().isNotEmpty) 'sessionCode': sessionCode.trim().toUpperCase(),
      if (sessionId != null && sessionId.trim().isNotEmpty) 'sessionId': sessionId.trim(),
    };

    final response = await _httpClient.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
      body: jsonEncode(payload),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final errorMessage = data['error'] as String? ?? 'Gagal mencatat absensi via QR (HTTP ${response.statusCode})';
    throw Exception(errorMessage);
  }
}
