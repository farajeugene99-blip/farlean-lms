import fs from 'fs';
import path from 'path';
import type { UserRecord } from 'firebase-admin/auth';

/**
 * Script Seeding 20 Akun Sampel Mahasiswa UNESA & Auto-Join Kelas Target
 *
 * Kelas Target Default:
 * - JARKOM25 (Jaringan Komputer)
 * - PEMOL25  (Pemrograman Mobile)
 * - PEMVIS25 (Pemrograman Visual)
 * - PEMEB25  (Pemrograman Web)
 *
 * Spesifikasi Akun:
 * - Email: mhs01@mhs.unesa.ac.id s/d mhs20@mhs.unesa.ac.id
 * - Password: Mahasiswa123!
 * - NIM: 24050974001 s/d 24050974020
 * - Role: 'USER' (Custom Claims & Firestore users/{uid}.role)
 * - Account Type: 'MAHASISWA'
 * - Profile Completed: true, Email Verified: true
 *
 * Penggunaan:
 *   ALLOW_PRODUCTION_SEED=true npm run seed:students
 *   Atau: npx tsx scripts/seed-20-students.ts --production
 *   Filter kelas tertentu: npx tsx scripts/seed-20-students.ts --production --classes=PEMOL25,PEMVIS25,PEMEB25
 */

// 1. Baca file environment (temp prod.env terlebih dahulu, lalu .env.local) jika variabel belum diset
function loadEnvIfAvailable(filePath: string) {
  if (fs.existsSync(filePath)) {
    try {
      const content = fs.readFileSync(filePath, 'utf8');
      for (const rawLine of content.split('\n')) {
        const trimmed = rawLine.replace(/\r$/, '').trim();
        if (!trimmed || trimmed.startsWith('#')) continue;
        const eqIdx = trimmed.indexOf('=');
        if (eqIdx > 0) {
          const key = trimmed.slice(0, eqIdx).trim();
          let val = trimmed.slice(eqIdx + 1).trim();
          if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
            val = val.slice(1, -1);
          }
          if (!process.env[key]) {
            process.env[key] = val;
          }
        }
      }
    } catch (_) {}
  }
}

const tempRoot = process.env.TEMP || process.env.TMP || 'C:\\Users\\Farle\\AppData\\Local\\Temp';
const candidateProdEnvs = [
  process.env.SEED_ENV_FILE,
  path.join(tempRoot, 'antigravity', 'prod.env'),
  path.join(tempRoot, 'prod.env'),
].filter((p): p is string => Boolean(p));

for (const envFile of candidateProdEnvs) {
  loadEnvIfAvailable(envFile);
}
loadEnvIfAvailable(path.resolve(process.cwd(), '.env.local'));

// 2. Safety Guard & Pembersihan Host Emulator untuk Target Production
const isProdExplicit =
  process.env.ALLOW_PRODUCTION_SEED === 'true' || process.argv.includes('--production');

if (isProdExplicit) {
  // KRITIS: Hapus variabel emulator secara eksplisit SEBELUM dynamic import firebaseAdmin / Admin SDK
  delete process.env.FIRESTORE_EMULATOR_HOST;
  delete process.env.FIREBASE_AUTH_EMULATOR_HOST;
  console.log('🌐 [Mode Produksi] Variabel emulator host dibersihkan secara eksplisit.');
}

const isEmulator = Boolean(
  process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST
);

if (!isEmulator && !isProdExplicit) {
  console.error('\n🚨 ========================================================');
  console.error('❌ FATAL: Script seeding mendeteksi lingkungan non-emulator!');
  console.error('Untuk mengeksekusi pada project Cloud / Produksi Firebase, jalankan:');
  console.error('  ALLOW_PRODUCTION_SEED=true npm run seed:students');
  console.error('Atau tambahkan argumen --production');
  console.error('========================================================\n');
  process.exit(1);
}

const projectId = process.env.FIREBASE_PROJECT_ID || 'farlean-lms';

if (
  isProdExplicit &&
  !process.env.GOOGLE_APPLICATION_CREDENTIALS &&
  !(process.env.FIREBASE_CLIENT_EMAIL && process.env.FIREBASE_PRIVATE_KEY)
) {
  const adcDirs = [
    process.env.APPDATA ? path.join(process.env.APPDATA, 'firebase') : null,
    process.env.HOME ? path.join(process.env.HOME, '.config', 'firebase') : null,
  ].filter((d): d is string => Boolean(d));

  for (const dir of adcDirs) {
    if (fs.existsSync(dir)) {
      const files = fs
        .readdirSync(dir)
        .filter((f) => f.endsWith('_application_default_credentials.json'));
      if (files.length > 0) {
        process.env.GOOGLE_APPLICATION_CREDENTIALS = path.join(dir, files[0]);
        break;
      }
    }
  }
}

// 4. Data 20 Mahasiswa UNESA
interface StudentSample {
  email: string;
  nim: string;
  name: string;
}

const DEFAULT_PASSWORD = 'Mahasiswa123!';
const DEFAULT_TARGET_CLASS_CODES = ['JARKOM25', 'PEMOL25', 'PEMVIS25', 'PEMEB25'];

function parseTargetClassCodes(): string[] {
  const arg = process.argv.find((a) => a.startsWith('--classes='));
  const raw = arg ? arg.slice('--classes='.length) : process.env.SEED_CLASS_CODES;
  if (!raw || !raw.trim()) {
    return DEFAULT_TARGET_CLASS_CODES;
  }
  const parsed = raw
    .split(',')
    .map((code) => code.trim().toUpperCase())
    .filter(Boolean);
  return parsed.length > 0 ? Array.from(new Set(parsed)) : DEFAULT_TARGET_CLASS_CODES;
}

const TARGET_CLASS_CODES = parseTargetClassCodes();

interface TargetClassInfo {
  id: string;
  code: string;
  name: string;
}

const STUDENTS: StudentSample[] = [
  { email: 'mhs01@mhs.unesa.ac.id', nim: '24050974001', name: 'Aditya Pratama' },
  { email: 'mhs02@mhs.unesa.ac.id', nim: '24050974002', name: 'Budi Santoso' },
  { email: 'mhs03@mhs.unesa.ac.id', nim: '24050974003', name: 'Citra Dewi Lestari' },
  { email: 'mhs04@mhs.unesa.ac.id', nim: '24050974004', name: 'Dimas Wahyu Nugroho' },
  { email: 'mhs05@mhs.unesa.ac.id', nim: '24050974005', name: 'Eka Putri Rahmadani' },
  { email: 'mhs06@mhs.unesa.ac.id', nim: '24050974006', name: 'Fajar Ramadhan' },
  { email: 'mhs07@mhs.unesa.ac.id', nim: '24050974007', name: 'Gita Anggraini' },
  { email: 'mhs08@mhs.unesa.ac.id', nim: '24050974008', name: 'Hendra Kurniawan' },
  { email: 'mhs09@mhs.unesa.ac.id', nim: '24050974009', name: 'Indah Permatasari' },
  { email: 'mhs10@mhs.unesa.ac.id', nim: '24050974010', name: 'Joko Prasetyo' },
  { email: 'mhs11@mhs.unesa.ac.id', nim: '24050974011', name: 'Kartika Sari' },
  { email: 'mhs12@mhs.unesa.ac.id', nim: '24050974012', name: 'Lucky Firmansyah' },
  { email: 'mhs13@mhs.unesa.ac.id', nim: '24050974013', name: 'Muhammad Rizky' },
  { email: 'mhs14@mhs.unesa.ac.id', nim: '24050974014', name: 'Nadia Putri Utami' },
  { email: 'mhs15@mhs.unesa.ac.id', nim: '24050974015', name: 'Oktavia Nur Aini' },
  { email: 'mhs16@mhs.unesa.ac.id', nim: '24050974016', name: 'Panji Tri Wicaksono' },
  { email: 'mhs17@mhs.unesa.ac.id', nim: '24050974017', name: 'Qoriatul Azizah' },
  { email: 'mhs18@mhs.unesa.ac.id', nim: '24050974018', name: 'Rian Hidayat' },
  { email: 'mhs19@mhs.unesa.ac.id', nim: '24050974019', name: 'Siti Nurhaliza' },
  { email: 'mhs20@mhs.unesa.ac.id', nim: '24050974020', name: 'Taufik Hidayatullah' },
];

async function findTargetClass(
  db: FirebaseFirestore.Firestore,
  code: string
): Promise<{ id: string; name: string } | null> {
  // Cek mapping cepat class_codes/{code}
  const codeDoc = await db.collection('class_codes').doc(code).get();
  if (codeDoc.exists && codeDoc.data()?.class_id) {
    const classId = codeDoc.data()!.class_id as string;
    const classDoc = await db.collection('classes').doc(classId).get();
    if (classDoc.exists) {
      return { id: classId, name: classDoc.data()?.name || code };
    }
  }

  // Fallback query langsung ke koleksi classes
  const querySnap = await db.collection('classes').where('code', '==', code).limit(1).get();
  if (!querySnap.empty) {
    const doc = querySnap.docs[0];
    return { id: doc.id, name: doc.data()?.name || code };
  }

  return null;
}

async function main() {
  // Inisialisasi Firebase Admin secara eksplisit SETELAH pembersihan env emulator
  const { initializeApp, getApps, cert, applicationDefault } = await import('firebase-admin/app');
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL?.trim();
  const rawPrivateKey = process.env.FIREBASE_PRIVATE_KEY;
  const privateKey = rawPrivateKey ? rawPrivateKey.replace(/\\n/g, '\n').trim() : undefined;

  if (!getApps().length) {
    if (clientEmail && privateKey) {
      initializeApp({
        credential: cert({ projectId, clientEmail, privateKey }),
        projectId,
      });
      console.log(`🔑 Firebase Admin diinisialisasi dengan Service Account (${clientEmail})`);
    } else if (isProdExplicit) {
      initializeApp({
        credential: applicationDefault(),
        projectId,
      });
      console.log(
        `🌐 Firebase Admin diinisialisasi dengan Application Default Credentials (${projectId})`
      );
    }
  }

  // Dynamic import dilakukan SETELAH pembersihan env emulator & inisialisasi app
  const { db, auth, FieldValue } = await import('../lib/firebaseAdmin');
  const { bootstrapUser } = await import('../lib/bootstrapUser');

  console.log('\n========================================================');
  console.log(`🚀 Memulai Provisioning 20 Akun Mahasiswa UNESA (${PROJECT_ID_LABEL(projectId)})`);
  console.log(`🎯 Target Kelas: ${TARGET_CLASS_CODES.join(', ')}`);
  console.log('========================================================\n');

  // 1. Temukan semua kelas target
  const targetClasses: TargetClassInfo[] = [];
  const missingClassCodes: string[] = [];

  for (const code of TARGET_CLASS_CODES) {
    const found = await findTargetClass(db, code);
    if (found) {
      targetClasses.push({ id: found.id, code, name: found.name });
      console.log(`✅ Kelas target ditemukan: "${found.name}" (ID: ${found.id}, Kode: ${code})`);
    } else {
      missingClassCodes.push(code);
      console.warn(`⚠️ Peringatan: Dokumen kelas dengan kode "${code}" tidak ditemukan di database.`);
    }
  }

  if (targetClasses.length === 0) {
    console.warn('\n⚠️ Tidak ada kelas target yang ditemukan. Auto-join ke kelas akan dilewati.\n');
  }

  let createdCount = 0;
  let updatedCount = 0;
  let enrolledStudentCount = 0;
  let totalMembershipsEnrolled = 0;
  let errorCount = 0;
  const classEnrollCounts = new Map<string, number>();
  for (const tc of targetClasses) {
    classEnrollCounts.set(tc.code, 0);
  }

  // 2. Eksekusi sekuensial (for...of) untuk menghindari rate limit Firebase Auth Production
  for (const [idx, student] of STUDENTS.entries()) {
    const indexLabel = `[${idx + 1}/${STUDENTS.length}]`;

    try {
      let userRecord: UserRecord;

      try {
        userRecord = await auth.getUserByEmail(student.email);
        // Akun sudah ada: perbarui password, displayName, dan pastikan emailVerified true
        await auth.updateUser(userRecord.uid, {
          displayName: student.name,
          password: DEFAULT_PASSWORD,
          emailVerified: true,
        });
        updatedCount++;
        process.stdout.write(`${indexLabel} [EXISTS]  ${student.email} (${student.name}, NIM: ${student.nim}) -> `);
      } catch (authErr: any) {
        if (authErr?.code === 'auth/user-not-found') {
          userRecord = await auth.createUser({
            email: student.email,
            password: DEFAULT_PASSWORD,
            displayName: student.name,
            emailVerified: true,
          });
          createdCount++;
          process.stdout.write(`${indexLabel} [CREATED] ${student.email} (${student.name}, NIM: ${student.nim}) -> `);
        } else {
          throw authErr;
        }
      }

      // 3. Set Custom Claims role: 'USER'
      await auth.setCustomUserClaims(userRecord.uid, { role: 'USER' });

      // 4. Inisialisasi/Perbarui Firestore via bootstrapUser
      const bootstrapRes = await bootstrapUser({
        uid: userRecord.uid,
        email: student.email,
        emailVerified: true,
        name: student.name,
        initialRole: 'USER',
        initialAccountType: 'MAHASISWA',
        completeProfile: true,
        nimNip: student.nim,
      });

      // 5. Auto-join ke semua kelas target yang ditemukan (skema 100% identik dengan join-class.ts)
      let joinStatus = 'Skip (No Target Classes)';
      if (targetClasses.length > 0) {
        const batch = db.batch();
        const joinedCodes: string[] = [];

        for (const targetClass of targetClasses) {
          const memberRef = db
            .collection('classes')
            .doc(targetClass.id)
            .collection('members')
            .doc(userRecord.uid);
          const enrolledRef = db
            .collection('users')
            .doc(userRecord.uid)
            .collection('enrolled_classes')
            .doc(targetClass.id);

          const [memberSnap, enrolledSnap] = await Promise.all([
            memberRef.get(),
            enrolledRef.get(),
          ]);

          const memberData: Record<string, any> = {
            display_name: student.name,
            account_type: 'MAHASISWA',
            status: 'active',
          };
          if (!memberSnap.exists || !memberSnap.data()?.joined_at) {
            memberData.joined_at = FieldValue.serverTimestamp();
          }

          const enrolledData: Record<string, any> = {
            class_id: targetClass.id,
            status: 'active',
          };
          if (!enrolledSnap.exists || !enrolledSnap.data()?.joined_at) {
            enrolledData.joined_at = FieldValue.serverTimestamp();
          }

          batch.set(memberRef, memberData, { merge: true });
          batch.set(enrolledRef, enrolledData, { merge: true });
          joinedCodes.push(targetClass.code);
          classEnrollCounts.set(targetClass.code, (classEnrollCounts.get(targetClass.code) || 0) + 1);
        }

        await batch.commit();
        enrolledStudentCount++;
        totalMembershipsEnrolled += joinedCodes.length;
        joinStatus = `Enrolled (${joinedCodes.join(', ')})`;
      }

      console.log(`OK (Claims: USER, Role: ${bootstrapRes.role}, NIM: ${bootstrapRes.nim}, ${joinStatus})`);
    } catch (err: any) {
      errorCount++;
      console.error(`\n❌ Gagal memproses ${student.email}:`, err?.message || err);
    }
  }

  // 6. Update counter jumlah anggota pada setiap dokumen kelas target
  if (targetClasses.length > 0) {
    console.log('\n📊 Memperbarui counter member_count kelas target:');
    for (const targetClass of targetClasses) {
      try {
        const membersColl = db.collection('classes').doc(targetClass.id).collection('members');
        const countSnap = await membersColl.where('status', '==', 'active').count().get();
        const totalMembers = countSnap.data().count;

        await db.collection('classes').doc(targetClass.id).update({
          member_count: totalMembers,
          updated_at: FieldValue.serverTimestamp(),
        });

        console.log(`   - "${targetClass.name}" (${targetClass.code}): ${totalMembers} anggota aktif.`);
      } catch (counterErr: any) {
        console.warn(`   ⚠️ Gagal memperbarui counter member_count untuk ${targetClass.code}:`, counterErr?.message);
      }
    }
  }

  console.log('\n========================================================');
  console.log('🎉 SEEDING SELESAI');
  console.log(`- Akun Baru Dibuat        : ${createdCount}`);
  console.log(`- Akun Diperbarui         : ${updatedCount}`);
  console.log(`- Mahasiswa Terdaftar     : ${enrolledStudentCount}/${STUDENTS.length}`);
  console.log(`- Total Record Membership : ${totalMembershipsEnrolled}`);
  for (const [code, count] of classEnrollCounts.entries()) {
    console.log(`  * ${code.padEnd(10)}: ${count} mahasiswa`);
  }
  if (missingClassCodes.length > 0) {
    console.log(`- Kelas Tidak Ditemukan   : ${missingClassCodes.join(', ')}`);
  }
  console.log(`- Gagal / Error           : ${errorCount}`);
  console.log('========================================================\n');
}

function PROJECT_ID_LABEL(id: string) {
  return id || 'farlean-lms';
}

main().catch((err) => {
  console.error('\n❌ Fatal error during seeding:', err);
  process.exit(1);
});
