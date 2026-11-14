import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../models/class_member.dart';
import '../models/classroom.dart';

class ClassRepository {
  final http.Client _httpClient;
  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  ClassRepository({
    http.Client? httpClient,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _httpClient = httpClient ?? http.Client(),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
        _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null);

  Future<String?> _getIdToken() async {
    final user = _auth?.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  /// Mengambil daftar kelas pengguna (yang dimiliki dan yang diikuti)
  Future<Map<String, List<Classroom>>> getMyClasses() async {
    Object? backendError;
    final token = await _getIdToken();
    if (token != null) {
      try {
        final response = await _httpClient.get(
          Uri.parse(ApiConfig.myClassesUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final ownedList = (data['owned'] as List? ?? [])
              .map((c) => Classroom.fromMap(c as Map<String, dynamic>, id: c['id'] ?? ''))
              .toList();
          final joinedList = (data['joined'] as List? ?? [])
              .map((c) => Classroom.fromMap(c as Map<String, dynamic>, id: c['id'] ?? ''))
              .toList();

          return {'owned': ownedList, 'joined': joinedList};
        } else {
          backendError = StateError('Backend API error code: ${response.statusCode}');
        }
      } catch (e) {
        backendError = e;
        debugPrint('Catatan getMyClasses backend fallback: $e');
      }
    }

    // Fallback direct Firestore
    final firestore = _firestore;
    final uid = _auth?.currentUser?.uid;
    if (firestore == null || uid == null) {
      if (backendError != null) throw backendError;
      return {'owned': [], 'joined': []};
    }

    try {
      // 1. Kelas yang dimiliki (Owned)
      final ownedSnap = await firestore
          .collection('classes')
          .where('teacher_id', isEqualTo: uid)
          .get();

      final owned = ownedSnap.docs.map(Classroom.fromFirestore).toList();
      final ownedIds = owned.map((c) => c.id).toSet();

      // 2. Kelas yang diikuti (Joined) via users/{uid}/enrolled_classes
      final List<Classroom> joined = [];
      try {
        final enrolledSnap = await firestore
            .collection('users')
            .doc(uid)
            .collection('enrolled_classes')
            .get();

        for (final enrolledDoc in enrolledSnap.docs) {
          final classId = enrolledDoc.id;
          if (ownedIds.contains(classId)) continue;

          final enrolledData = enrolledDoc.data();
          // Verifikasi status dari members/{uid} sebagai Single Source of Truth,
          // sama seperti yang dilakukan backend my-classes handler.
          String memberStatus;
          try {
            final memberDoc = await firestore
                .collection('classes')
                .doc(classId)
                .collection('members')
                .doc(uid)
                .get();
            if (!memberDoc.exists) continue;
            memberStatus = ((memberDoc.data()?['status'] as String?) ??
                    enrolledData['status'] as String? ??
                    'active')
                .toLowerCase();
          } catch (_) {
            memberStatus =
                (enrolledData['status'] as String? ?? 'active').toLowerCase();
          }
          if (memberStatus == 'removed') continue;

          // Isolasi pembacaan dokumen classes/{classId} per item dengan try-catch
          try {
            final classDoc = await firestore.collection('classes').doc(classId).get();
            if (classDoc.exists) {
              final classData = classDoc.data() ?? {};
              joined.add(Classroom.fromMap(
                {
                  ...classData,
                  'membership_status': memberStatus,
                },
                id: classDoc.id,
              ));
            }
          } catch (itemErr) {
            // Isolasi kegagalan per-item (misal class pending belum boleh baca detail kelas penuh)
            debugPrint('Catatan item fallback kelas $classId: $itemErr');
            if (memberStatus == 'pending') {
              joined.add(Classroom(
                id: classId,
                name: enrolledData['class_name'] as String? ?? 'Kelas Menunggu Persetujuan',
                teacherId: '',
                status: 'Active',
                membershipStatus: 'pending',
              ));
            }
          }
        }
      } catch (enrolledErr) {
        debugPrint('Catatan baca enrolled_classes: $enrolledErr');
      }

      return {'owned': owned, 'joined': joined};
    } catch (firestoreErr) {
      debugPrint('Catatan Firestore getMyClasses: $firestoreErr');
      if (backendError != null) {
        throw StateError('Gagal memuat kelas dari server maupun database lokal: $backendError; $firestoreErr');
      }
      rethrow;
    }
  }

  /// Mengambil detail satu kelas berdasarkan ID
  Future<Classroom?> getClass(String classId) async {
    final firestore = _firestore;
    if (firestore == null) return null;

    try {
      final doc = await firestore.collection('classes').doc(classId).get();
      if (doc.exists) {
        return Classroom.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Catatan getClass: $e');
      rethrow;
    }
    return null;
  }

  /// Membuat kelas baru melalui Backend API (menjamin transaksi atomik kode kelas)
  Future<Classroom> createClass({
    required String name,
    String description = '',
    String? customCode,
  }) async {
    final token = await _getIdToken();
    if (token == null) {
      throw StateError('Sesi pengguna tidak valid. Silakan login terlebih dahulu.');
    }

    final response = await _httpClient.post(
      Uri.parse(ApiConfig.createClassUrl),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name': name.trim(),
        'description': description.trim(),
        if (customCode != null && customCode.trim().isNotEmpty)
          'customCode': customCode.trim().toUpperCase(),
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 201) {
      return Classroom(
        id: data['classId'] ?? '',
        name: data['name'] ?? name,
        code: data['code'] ?? '',
        description: description,
        teacherId: data['teacherId'] ?? _auth?.currentUser?.uid ?? '',
        status: 'Active',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    } else {
      throw StateError(data['error'] ?? 'Gagal membuat kelas.');
    }
  }

  /// Memperbarui informasi nama dan deskripsi kelas
  Future<void> updateClass(Classroom classroom) async {
    final firestore = _firestore;
    if (firestore == null) return;

    try {
      await firestore.collection('classes').doc(classroom.id).update({
        'name': classroom.name,
        'description': classroom.description,
        'status': classroom.status,
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Catatan updateClass: $e');
      rethrow;
    }
  }

  /// Mengarsipkan kelas
  Future<void> archiveClass(String classId) async {
    final firestore = _firestore;
    if (firestore == null) return;

    try {
      await firestore.collection('classes').doc(classId).update({
        'status': 'Archived',
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Catatan archiveClass: $e');
      rethrow;
    }
  }

  /// Mengaktifkan kembali kelas yang berstatus Archived
  Future<void> reactivateClass(String classId) async {
    final firestore = _firestore;
    if (firestore == null) return;

    try {
      await firestore.collection('classes').doc(classId).update({
        'status': 'Active',
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Catatan reactivateClass: $e');
      rethrow;
    }
  }

  /// Mengambil daftar anggota kelas dengan perlindungan privasi
  Future<List<ClassMember>> getClassMembers(String classId) async {
    final token = await _getIdToken();
    if (token != null) {
      try {
        final uri = Uri.parse('${ApiConfig.classMembersUrl}?classId=$classId');
        final response = await _httpClient.get(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final list = (data['members'] as List? ?? []).map((m) {
            return ClassMember.fromMap(m as Map<String, dynamic>, uid: m['uid'] ?? '');
          }).toList();
          return list;
        }
      } catch (e) {
        debugPrint('Catatan getClassMembers backend fallback: $e');
      }
    }

    // Fallback direct Firestore
    final firestore = _firestore;
    if (firestore == null) return [];

    try {
      final snap = await firestore
          .collection('classes')
          .doc(classId)
          .collection('members')
          .get();

      return snap.docs.map(ClassMember.fromFirestore).toList();
    } catch (e) {
      debugPrint('Catatan getClassMembers: $e');
      return [];
    }
  }

  /// Mengambil data keanggotaan pengguna sendiri di kelas tertentu
  Future<ClassMember?> getMyMembership(String classId, String uid) async {
    final firestore = _firestore;
    if (firestore == null || uid.isEmpty) return null;

    try {
      final doc = await firestore
          .collection('classes')
          .doc(classId)
          .collection('members')
          .doc(uid)
          .get();

      if (doc.exists) {
        return ClassMember.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Catatan getMyMembership: $e');
    }
    return null;
  }

  /// Mengambil rekap nilai pretest seluruh kelas (khusus dosen/owner kelas)
  Future<Map<String, double>> getClassPretestScores(String classId) async {
    final firestore = _firestore;
    if (firestore == null) return {};
    try {
      final snap = await firestore
          .collection('classes')
          .doc(classId)
          .collection('pretest_scores')
          .get();
      final Map<String, double> scores = {};
      for (final doc in snap.docs) {
        final data = doc.data();
        final userId = data['user_id'] as String?;
        final testId = data['test_id'] as String?;
        final score = (data['best_score'] as num?)?.toDouble() ?? 0.0;
        if (userId != null && testId != null) {
          scores['${testId}_$userId'] = score;
        }
      }
      return scores;
    } catch (e) {
      debugPrint('Catatan baca pretest scores: $e');
      return {};
    }
  }

  /// Mengambil rekap nilai posttest seluruh kelas (khusus dosen/owner kelas)
  Future<Map<String, double>> getClassPosttestScores(String classId) async {
    final firestore = _firestore;
    if (firestore == null) return {};
    try {
      final snap = await firestore
          .collection('classes')
          .doc(classId)
          .collection('posttest_scores')
          .get();
      final Map<String, double> scores = {};
      for (final doc in snap.docs) {
        final data = doc.data();
        final userId = data['user_id'] as String?;
        final testId = data['test_id'] as String?;
        final score = (data['best_score'] as num?)?.toDouble() ?? 0.0;
        if (userId != null && testId != null) {
          scores['${testId}_$userId'] = score;
        }
      }
      return scores;
    } catch (e) {
      debugPrint('Catatan baca posttest scores: $e');
      return {};
    }
  }

  /// Mengambil nilai pretest & posttest pribadi siswa
  Future<Map<String, double>> getStudentScores({
    required String classId,
    required String uid,
  }) async {
    final firestore = _firestore;
    if (firestore == null) return {};
    final Map<String, double> scores = {};
    try {
      final preSnap = await firestore
          .collection('classes')
          .doc(classId)
          .collection('pretest_scores')
          .where('user_id', isEqualTo: uid)
          .get();
      for (final doc in preSnap.docs) {
        final data = doc.data();
        final testId = data['test_id'] as String?;
        final score = (data['best_score'] as num?)?.toDouble() ?? 0.0;
        if (testId != null) scores['pre_$testId'] = score;
      }

      final postSnap = await firestore
          .collection('classes')
          .doc(classId)
          .collection('posttest_scores')
          .where('user_id', isEqualTo: uid)
          .get();
      for (final doc in postSnap.docs) {
        final data = doc.data();
        final testId = data['test_id'] as String?;
        final score = (data['best_score'] as num?)?.toDouble() ?? 0.0;
        if (testId != null) scores['post_$testId'] = score;
      }
    } catch (e) {
      debugPrint('Catatan baca nilai siswa: $e');
    }
    return scores;
  }

  /// Memperbarui status keanggotaan siswa (khusus Dosen/Owner kelas & Admin)
  /// Mendukung approval ('active') atau rejection/removal ('removed')
  Future<void> updateMemberStatus({
    required String classId,
    required String memberUid,
    required MemberStatus status,
  }) async {
    final firestore = _firestore;
    if (firestore == null) {
      throw StateError('Firestore belum diinisialisasi.');
    }

    try {
      final memberRef = firestore
          .collection('classes')
          .doc(classId)
          .collection('members')
          .doc(memberUid);

      await memberRef.update({
        'status': status.value,
        'updated_at': FieldValue.serverTimestamp(),
      });

      // Sinkronisasi juga ke enrolled_classes jika diizinkan (best-effort)
      try {
        final enrolledRef = firestore
            .collection('users')
            .doc(memberUid)
            .collection('enrolled_classes')
            .doc(classId);
        await enrolledRef.update({
          'status': status.value,
        });
      } catch (_) {
        // Enrolled classes dilindungi rules, backend my-classes akan self-heal
      }
    } catch (e) {
      debugPrint('Catatan updateMemberStatus: $e');
      rethrow;
    }
  }
}
