import 'package:cloud_firestore/cloud_firestore.dart';

enum AttendanceStatus {
  hadir('hadir'),
  tidakHadir('tidak_hadir'),
  sakit('sakit'),
  izin('izin');

  final String value;
  const AttendanceStatus(this.value);

  static AttendanceStatus fromValue(String? val) {
    if (val == null) return AttendanceStatus.hadir;
    final normalized = val.trim().toLowerCase();
    for (final s in AttendanceStatus.values) {
      if (s.value == normalized) return s;
    }
    return AttendanceStatus.hadir;
  }

  String get displayName {
    switch (this) {
      case AttendanceStatus.hadir:
        return 'Hadir';
      case AttendanceStatus.tidakHadir:
        return 'Tidak Hadir';
      case AttendanceStatus.sakit:
        return 'Sakit';
      case AttendanceStatus.izin:
        return 'Izin';
    }
  }
}

enum AttendanceMethod {
  manual('manual'),
  qr('qr');

  final String value;
  const AttendanceMethod(this.value);

  static AttendanceMethod fromValue(String? val) {
    if (val == null) return AttendanceMethod.manual;
    final normalized = val.trim().toLowerCase();
    for (final m in AttendanceMethod.values) {
      if (m.value == normalized) return m;
    }
    return AttendanceMethod.manual;
  }
}

class AttendanceRecord {
  final String id;
  final String classId;
  final String meetingId;
  final String studentId;
  final String studentNameSnapshot;
  final AttendanceStatus status;
  final AttendanceMethod attendanceMethod;
  final DateTime? recordedAt;
  final String? recordedBy;
  final DateTime? updatedAt;
  final String? updatedBy;

  const AttendanceRecord({
    required this.id,
    required this.classId,
    required this.meetingId,
    required this.studentId,
    required this.studentNameSnapshot,
    required this.status,
    required this.attendanceMethod,
    this.recordedAt,
    this.recordedBy,
    this.updatedAt,
    this.updatedBy,
  });

  static String generateId({required String meetingId, required String studentId}) {
    return '${meetingId}_$studentId';
  }

  factory AttendanceRecord.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AttendanceRecord.fromMap(doc.data() ?? {}, doc.id);
  }

  factory AttendanceRecord.fromMap(Map<String, dynamic> map, String id) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return AttendanceRecord(
      id: id,
      classId: map['class_id'] as String? ?? '',
      meetingId: map['meeting_id'] as String? ?? '',
      studentId: map['student_id'] as String? ?? '',
      studentNameSnapshot: map['student_name_snapshot'] as String? ?? '',
      status: AttendanceStatus.fromValue(map['status'] as String?),
      attendanceMethod: AttendanceMethod.fromValue(map['attendance_method'] as String?),
      recordedAt: parseDate(map['recorded_at']),
      recordedBy: map['recorded_by'] as String?,
      updatedAt: parseDate(map['updated_at']),
      updatedBy: map['updated_by'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'class_id': classId,
      'meeting_id': meetingId,
      'student_id': studentId,
      'student_name_snapshot': studentNameSnapshot,
      'status': status.value,
      'attendance_method': attendanceMethod.value,
      if (recordedAt != null) 'recorded_at': Timestamp.fromDate(recordedAt!),
      if (recordedBy != null) 'recorded_by': recordedBy,
      if (updatedAt != null) 'updated_at': Timestamp.fromDate(updatedAt!),
      if (updatedBy != null) 'updated_by': updatedBy,
    };
  }

  AttendanceRecord copyWith({
    String? id,
    String? classId,
    String? meetingId,
    String? studentId,
    String? studentNameSnapshot,
    AttendanceStatus? status,
    AttendanceMethod? attendanceMethod,
    DateTime? recordedAt,
    String? recordedBy,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      classId: classId ?? this.classId,
      meetingId: meetingId ?? this.meetingId,
      studentId: studentId ?? this.studentId,
      studentNameSnapshot: studentNameSnapshot ?? this.studentNameSnapshot,
      status: status ?? this.status,
      attendanceMethod: attendanceMethod ?? this.attendanceMethod,
      recordedAt: recordedAt ?? this.recordedAt,
      recordedBy: recordedBy ?? this.recordedBy,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
