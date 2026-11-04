import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceSession {
  final String id;
  final String classId;
  final String meetingId;
  final String sessionCode;
  final String createdBy;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool isActive;

  const AttendanceSession({
    required this.id,
    required this.classId,
    required this.meetingId,
    required this.sessionCode,
    required this.createdBy,
    required this.createdAt,
    required this.expiresAt,
    this.isActive = true,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isValid => isActive && !isExpired;

  static String generateShortCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // Tanpa karakter ambigu O, 0, 1, I
    final rnd = Random.secure();
    return List.generate(6, (index) => chars[rnd.nextInt(chars.length)]).join();
  }

  factory AttendanceSession.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AttendanceSession.fromMap(doc.data() ?? {}, doc.id);
  }

  factory AttendanceSession.fromMap(Map<String, dynamic> map, String id) {
    DateTime parseDate(dynamic val, DateTime fallback) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) {
        final parsed = DateTime.tryParse(val);
        if (parsed != null) return parsed;
      }
      return fallback;
    }

    final now = DateTime.now();
    return AttendanceSession(
      id: id,
      classId: map['class_id'] as String? ?? '',
      meetingId: map['meeting_id'] as String? ?? '',
      sessionCode: map['session_code'] as String? ?? '',
      createdBy: map['created_by'] as String? ?? '',
      createdAt: parseDate(map['created_at'], now),
      expiresAt: parseDate(map['expires_at'], now.add(const Duration(minutes: 15))),
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'session_id': id,
      'class_id': classId,
      'meeting_id': meetingId,
      'session_code': sessionCode,
      'created_by': createdBy,
      'created_at': Timestamp.fromDate(createdAt),
      'expires_at': Timestamp.fromDate(expiresAt),
      'is_active': isActive,
    };
  }

  AttendanceSession copyWith({
    String? id,
    String? classId,
    String? meetingId,
    String? sessionCode,
    String? createdBy,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? isActive,
  }) {
    return AttendanceSession(
      id: id ?? this.id,
      classId: classId ?? this.classId,
      meetingId: meetingId ?? this.meetingId,
      sessionCode: sessionCode ?? this.sessionCode,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isActive: isActive ?? this.isActive,
    );
  }
}
