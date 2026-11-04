import type { VercelRequest, VercelResponse } from '@vercel/node';
import { db, verifyAuth, FieldValue } from '../../lib/firebaseAdmin';
import { applyCors } from '../../lib/cors';

/**
 * Handler Pencatatan Absensi Mahasiswa via QR Code / Short Code
 *
 * Mencegah kebocoran token QR dengan memvalidasi sesi server-side (Admin SDK).
 * Memvalidasi membership aktif, masa berlaku sesi QR, dan menolak duplikasi absensi.
 */
export default async function handler(req: VercelRequest, res: VercelResponse) {
  if (applyCors(req, res)) return;

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method Not Allowed' });
  }

  // 1. Verifikasi Auth (Wajib Terverifikasi)
  const user = await verifyAuth(req, res, { requireEmailVerified: true });
  if (!user) return;

  const { classId, meetingId, sessionCode, sessionId } = req.body || {};

  if (!classId || typeof classId !== 'string') {
    return res.status(400).json({ error: 'classId wajib disertakan.' });
  }
  if (!meetingId || typeof meetingId !== 'string') {
    return res.status(400).json({ error: 'meetingId wajib disertakan.' });
  }

  const cleanClassId = classId.trim();
  const cleanMeetingId = meetingId.trim();
  const cleanSessionCode = typeof sessionCode === 'string' ? sessionCode.trim().toUpperCase() : '';
  const cleanSessionId = typeof sessionId === 'string' ? sessionId.trim() : '';

  if (!cleanSessionCode && !cleanSessionId) {
    return res.status(400).json({ error: 'Kode sesi absensi (sessionCode atau sessionId) wajib disertakan.' });
  }

  try {
    // 2. Verifikasi status keanggotaan aktif mahasiswa di kelas ini
    const memberDoc = await db
      .collection('classes')
      .doc(cleanClassId)
      .collection('members')
      .doc(user.uid)
      .get();

    if (!memberDoc.exists || memberDoc.data()?.status !== 'active') {
      return res.status(403).json({
        error: 'Akses ditolak: Anda bukan anggota aktif di kelas ini.',
      });
    }

    const memberData = memberDoc.data() || {};
    const studentName = memberData.display_name || user.email || 'Mahasiswa';

    // 3. Cari dan validasi sesi absensi QR
    let sessionDoc: FirebaseFirestore.DocumentSnapshot | null = null;

    if (cleanSessionId) {
      const snap = await db.collection('attendance_sessions').doc(cleanSessionId).get();
      if (snap.exists) {
        sessionDoc = snap;
      }
    }

    if (!sessionDoc && cleanSessionCode) {
      const querySnap = await db
        .collection('attendance_sessions')
        .where('class_id', '==', cleanClassId)
        .where('meeting_id', '==', cleanMeetingId)
        .where('session_code', '==', cleanSessionCode)
        .where('is_active', '==', true)
        .limit(1)
        .get();

      if (!querySnap.empty) {
        sessionDoc = querySnap.docs[0];
      }
    }

    if (!sessionDoc || !sessionDoc.exists) {
      return res.status(404).json({
        error: 'Sesi absensi tidak ditemukan atau kode sesi tidak valid.',
      });
    }

    const sessionData = sessionDoc.data() || {};

    // Validasi integritas sesi terhadap kelas dan pertemuan
    if (sessionData.class_id !== cleanClassId || sessionData.meeting_id !== cleanMeetingId) {
      return res.status(400).json({
        error: 'Kode QR ini bukan untuk kelas atau pertemuan yang sedang dibuka.',
      });
    }

    // Validasi status aktif
    if (sessionData.is_active !== true) {
      return res.status(400).json({
        error: 'Sesi absensi QR telah ditutup oleh pengajar.',
      });
    }

    // Validasi masa berlaku (expires_at)
    const now = Date.now();
    const expiresAt = sessionData.expires_at?.toMillis
      ? sessionData.expires_at.toMillis()
      : (sessionData.expires_at ? new Date(sessionData.expires_at).getTime() : 0);

    if (expiresAt > 0 && now > expiresAt) {
      return res.status(400).json({
        error: 'Kode QR absensi telah kedaluwarsa. Silakan minta pengajar memperbarui sesi QR.',
      });
    }

    // 4. Periksa pencegahan duplikasi catatan absensi
    const attendanceDocId = `${cleanMeetingId}_${user.uid}`;
    const attendanceRef = db.collection('attendance').doc(attendanceDocId);
    const existingDoc = await attendanceRef.get();

    if (existingDoc.exists) {
      const existingData = existingDoc.data() || {};
      if (existingData.status === 'hadir') {
        return res.status(200).json({
          success: true,
          message: 'Kehadiran Anda sudah tercatat sebelumnya.',
          alreadyRecorded: true,
          attendance: {
            id: attendanceDocId,
            class_id: cleanClassId,
            meeting_id: cleanMeetingId,
            student_id: user.uid,
            status: 'hadir',
            attendance_method: existingData.attendance_method || 'qr',
          },
        });
      }
    }

    // 5. Catat absensi secara atomik
    const newRecord = {
      class_id: cleanClassId,
      meeting_id: cleanMeetingId,
      student_id: user.uid,
      student_name_snapshot: studentName,
      status: 'hadir',
      attendance_method: 'qr',
      recorded_at: existingDoc.exists ? (existingDoc.data()?.recorded_at || FieldValue.serverTimestamp()) : FieldValue.serverTimestamp(),
      recorded_by: user.uid,
      updated_at: FieldValue.serverTimestamp(),
      updated_by: user.uid,
    };

    await attendanceRef.set(newRecord, { merge: true });

    return res.status(200).json({
      success: true,
      message: 'Absensi pertemuan berhasil dicatat sebagai Hadir!',
      alreadyRecorded: false,
      attendance: {
        id: attendanceDocId,
        class_id: cleanClassId,
        meeting_id: cleanMeetingId,
        student_id: user.uid,
        student_name_snapshot: studentName,
        status: 'hadir',
        attendance_method: 'qr',
      },
    });
  } catch (error: any) {
    console.error('Catatan error attendance handler:', error);
    return res.status(500).json({
      error: 'Terjadi kesalahan sistem saat memproses absensi.',
      details: error?.message,
    });
  }
}
