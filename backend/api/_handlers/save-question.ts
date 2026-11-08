import type { VercelRequest, VercelResponse } from '@vercel/node';
import { db, verifyAuth, FieldValue } from '../../lib/firebaseAdmin';
import { applyCors } from '../../lib/cors';

const ALLOWED_BODY_FIELDS = new Set([
  'testId',
  'qid',
  'text',
  'options',
  'correct_option',
  'points',
  'explanation',
  'orderIndex',
  'order_index',
  'startOrderIndex',
  'start_order_index',
  'questions',
]);

interface ValidatedQuestionItem {
  qid?: string;
  text: string;
  options: string[];
  correct_option: number;
  points: number;
  explanation: string;
}

function validateSingleItem(item: any, itemIndexLabel?: string): { error?: string; data?: ValidatedQuestionItem } {
  const prefix = itemIndexLabel ? `${itemIndexLabel}: ` : '';

  if (!item || typeof item !== 'object') {
    return { error: `${prefix}Item soal tidak valid.` };
  }

  const { qid, text, options, explanation = '' } = item;
  const correctOptionRaw = item.correct_option !== undefined
    ? item.correct_option
    : (item.correctIndex !== undefined ? item.correctIndex : item.correctOption);

  if (!text || typeof text !== 'string' || text.trim().length === 0 || text.trim().length > 2000) {
    return { error: `${prefix}Teks soal wajib diisi dan maksimal 2000 karakter.` };
  }

  if (!Array.isArray(options) || options.length < 2) {
    return { error: `${prefix}Pilihan jawaban wajib berupa array dengan minimal 2 opsi.` };
  }

  if (options.length > 10) {
    return { error: `${prefix}Pilihan jawaban maksimal 10 opsi.` };
  }

  const cleanedOptions: string[] = [];
  for (let i = 0; i < options.length; i++) {
    const opt = options[i];
    if (typeof opt !== 'string' || opt.trim().length === 0 || opt.trim().length > 500) {
      return {
        error: `${prefix}Opsi ke-${i + 1} tidak valid (harus string tidak kosong dan maksimal 500 karakter).`,
      };
    }
    cleanedOptions.push(opt.trim());
  }

  if (
    typeof correctOptionRaw !== 'number' ||
    !Number.isInteger(correctOptionRaw) ||
    correctOptionRaw < 0 ||
    correctOptionRaw >= cleanedOptions.length
  ) {
    return {
      error: `${prefix}Indeks kunci jawaban (correct_option) harus bilangan bulat antara 0 dan ${cleanedOptions.length - 1}.`,
    };
  }

  const pointsRaw = item.points;
  const parsedPoints = typeof pointsRaw === 'number' && Number.isInteger(pointsRaw) ? pointsRaw : 10;
  if (parsedPoints < 1 || parsedPoints > 100) {
    return { error: `${prefix}Poin soal harus berupa bilangan bulat antara 1 dan 100.` };
  }

  if (explanation && (typeof explanation !== 'string' || explanation.length > 1000)) {
    return { error: `${prefix}Penjelasan maksimal 1000 karakter.` };
  }

  return {
    data: {
      qid: typeof qid === 'string' && qid.trim().length > 0 ? qid.trim() : undefined,
      text: text.trim(),
      options: cleanedOptions,
      correct_option: correctOptionRaw,
      points: parsedPoints,
      explanation: typeof explanation === 'string' ? explanation.trim() : '',
    },
  };
}

export default async function handler(req: VercelRequest, res: VercelResponse) {
  // 1. CORS Preflight
  if (applyCors(req, res)) return;

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method Not Allowed' });
  }

  // 2. Verifikasi Autentikasi (wajib email terverifikasi)
  const user = await verifyAuth(req, res, { requireEmailVerified: true });
  if (!user) return;

  // 3. Verifikasi Role (Hanya GURU dan ADMIN)
  const role = (user as any).role || 'USER';
  if (role !== 'GURU' && role !== 'ADMIN') {
    return res.status(403).json({
      error: 'Akses ditolak: Hanya Guru atau Admin yang berhak mengelola soal.',
    });
  }

  const body = req.body || {};

  // 4. Tolak field tidak sah (Strict Payload Validation)
  for (const key of Object.keys(body)) {
    if (!ALLOWED_BODY_FIELDS.has(key)) {
      return res.status(400).json({
        error: `Field tidak sah ditemukan dalam payload: ${key}`,
      });
    }
  }

  const testId = body.testId;
  if (!testId || typeof testId !== 'string' || testId.trim().length === 0) {
    return res.status(400).json({ error: 'testId wajib diisi.' });
  }

  const cleanTestId = testId.trim();
  const isBatch = Array.isArray(body.questions);

  try {
    // 5. Temukan Dokumen Induk (Periksa pretests dan posttests dari Firestore langsung)
    let parentDoc = await db.collection('pretests').doc(cleanTestId).get();
    let parentCollection = 'pretests';

    if (!parentDoc.exists) {
      parentDoc = await db.collection('posttests').doc(cleanTestId).get();
      parentCollection = 'posttests';
    }

    if (!parentDoc.exists) {
      return res.status(404).json({ error: 'Kuis (pretest/posttest) tidak ditemukan.' });
    }

    const parentData = parentDoc.data() || {};
    const classId = parentData.class_id;
    if (!classId) {
      return res.status(400).json({ error: 'Kuis tidak memiliki asosiasi class_id yang valid.' });
    }

    // 6. Verifikasi Hak Akses Kelas & Status Kelas
    const classDoc = await db.collection('classes').doc(classId).get();
    if (!classDoc.exists) {
      return res.status(404).json({ error: 'Kelas induk tidak ditemukan.' });
    }

    const classData = classDoc.data() || {};

    // Cek kelas Archived
    if (classData.status === 'Archived') {
      return res.status(400).json({
        error: 'Kelas berstatus Archived. Perubahan pada kuis atau soal ditolak.',
      });
    }

    // Cek Ownership: Guru hanya boleh mengelola kelas miliknya
    if (role !== 'ADMIN' && classData.teacher_id !== user.uid) {
      return res.status(403).json({
        error: 'Akses ditolak: Anda bukan pemilik kelas ini.',
      });
    }

    const questionsSubcol = db.collection(parentCollection).doc(cleanTestId).collection('questions');
    const answerKeyItemsSubcol = db.collection('answer_keys').doc(cleanTestId).collection('items');

    // ==============================================================
    // A. MODE BATCH (body.questions)
    // ==============================================================
    if (isBatch) {
      const rawQuestions: any[] = body.questions;
      if (rawQuestions.length === 0) {
        return res.status(400).json({ error: 'Array questions tidak boleh kosong.' });
      }

      if (rawQuestions.length > 200) {
        return res.status(400).json({ error: 'Maksimal 200 soal per request batch.' });
      }

      const validatedList: ValidatedQuestionItem[] = [];
      for (let idx = 0; idx < rawQuestions.length; idx++) {
        const itemResult = validateSingleItem(rawQuestions[idx], `Soal #${idx + 1}`);
        if (itemResult.error) {
          return res.status(400).json({ error: itemResult.error });
        }
        validatedList.push(itemResult.data!);
      }

      const startOrderIndex = typeof body.startOrderIndex === 'number'
        ? body.startOrderIndex
        : (typeof body.start_order_index === 'number' ? body.start_order_index : 1);

      const batch = db.batch();
      const savedQids: string[] = [];

      for (let idx = 0; idx < validatedList.length; idx++) {
        const item = validatedList[idx];
        const targetQid = item.qid || questionsSubcol.doc().id;
        savedQids.push(targetQid);
        const orderIndex = startOrderIndex + idx;

        batch.set(
          questionsSubcol.doc(targetQid),
          {
            text: item.text,
            type: 'multiple_choice',
            options: item.options,
            points: item.points,
            order_index: orderIndex,
            tag: 'general',
            version: 1,
            deleted: false,
            created_at: FieldValue.serverTimestamp(),
            updated_by: user.uid,
            updated_at: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        batch.set(
          answerKeyItemsSubcol.doc(targetQid),
          {
            qid: targetQid,
            correct_option: item.correct_option,
            explanation: item.explanation,
            points: item.points,
            version: 1,
            deleted: false,
            updated_by: user.uid,
            updated_at: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
      }

      await batch.commit();

      return res.status(200).json({
        success: true,
        count: validatedList.length,
        qids: savedQids,
        message: `${validatedList.length} soal dan kunci jawaban berhasil disimpan secara massal.`,
      });
    }

    // ==============================================================
    // B. MODE TUNGGAL (Single Question)
    // ==============================================================
    const itemResult = validateSingleItem(body);
    if (itemResult.error) {
      return res.status(400).json({ error: itemResult.error });
    }
    const singleData = itemResult.data!;

    const targetQid = (body.qid && typeof body.qid === 'string' && body.qid.trim().length > 0)
      ? body.qid.trim()
      : questionsSubcol.doc().id;

    const existingQDoc = await questionsSubcol.doc(targetQid).get();
    const currentVersion = existingQDoc.exists ? (existingQDoc.data()?.version || 1) : 0;
    const newVersion = currentVersion + 1;

    // Resolusi order_index dengan proteksi edit soal lama
    const rawOrder = typeof body.orderIndex === 'number'
      ? body.orderIndex
      : (typeof body.order_index === 'number' ? body.order_index : undefined);

    let finalOrderIndex: number;
    if (existingQDoc.exists) {
      // Pada mode edit: jika dosen mengirim orderIndex > 0, gunakan itu.
      // Jika tidak, pertahankan order_index lama dokumen.
      // JANGAN gunakan Date.now() agar soal lama tidak terlempar ke bawah!
      if (typeof rawOrder === 'number' && rawOrder > 0) {
        finalOrderIndex = rawOrder;
      } else if (typeof existingQDoc.data()?.order_index === 'number') {
        finalOrderIndex = existingQDoc.data()!.order_index;
      } else {
        finalOrderIndex = typeof rawOrder === 'number' ? rawOrder : 1;
      }
    } else {
      // Pada mode buat soal baru: gunakan orderIndex yang dikirim, atau fallback Date.now()
      finalOrderIndex = typeof rawOrder === 'number' && rawOrder > 0 ? rawOrder : Date.now();
    }

    const batch = db.batch();

    // Dokumen Soal
    batch.set(
      questionsSubcol.doc(targetQid),
      {
        text: singleData.text,
        type: 'multiple_choice',
        options: singleData.options,
        points: singleData.points,
        order_index: finalOrderIndex,
        tag: 'general',
        version: newVersion,
        deleted: false,
        ...(!existingQDoc.exists ? { created_at: FieldValue.serverTimestamp() } : {}),
        updated_by: user.uid,
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    // Dokumen Kunci Jawaban
    batch.set(
      answerKeyItemsSubcol.doc(targetQid),
      {
        qid: targetQid,
        correct_option: singleData.correct_option,
        explanation: singleData.explanation,
        points: singleData.points,
        version: newVersion,
        deleted: false,
        updated_by: user.uid,
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    await batch.commit();

    return res.status(200).json({
      success: true,
      qid: targetQid,
      version: newVersion,
      order_index: finalOrderIndex,
      message: 'Soal dan kunci jawaban berhasil disimpan secara atomik.',
    });
  } catch (err: any) {
    console.error('Error in save-question:', err);
    return res.status(500).json({ error: 'Terjadi kesalahan server saat menyimpan soal.' });
  }
}
