import fs from 'fs';
import path from 'path';
import type { UserRecord } from 'firebase-admin/auth';

/**
 * Script Seeding 5 Akun Mahasiswa Tambahan (Batch 2: mhs21–mhs25)
 *
 * Kelas Target:
 * - JARKOM25 (Jaringan Komputer)
 * - PEMOL25  (Pemrograman Mobile)
 * - PEMVIS25 (Pemrograman Visual)
 * - PEMEB25  (Pemrograman Web)
 *
 * Spesifikasi Akun:
 * - Email: mhs21@mhs.unesa.ac.id s/d mhs25@mhs.unesa.ac.id
 * - Password: Mahasiswa123!
 * - NIM: 24050974021 s/d 24050974025
 * - Role: 'USER' (Custom Claims & Firestore users/{uid}.role)
 * - Account Type: 'MAHASISWA'
 * - Profile Completed: true, Email Verified: true
 *
 * Penggunaan:
 *   ALLOW_PRODUCTION_SEED=true npx tsx scripts/seed-5-students-batch2.ts
 *   Atau: npx tsx scripts/seed-5-students-batch2.ts --production
 */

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

const isProdExplicit =
  process.env.ALLOW_PRODUCTION_SEED === 'true' || process.argv.includes('--production');

if (isProdExplicit) {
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
  console.error('  ALLOW_PRODUCTION_SEED=true npx tsx scripts/seed-5-students-batch2.ts');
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

interface StudentSample {
  email: string;
  nim: string;
  name: string;
  password: string;
}

const TARGET_CLASS_CODES = ['JARKOM25', 'PEMOL25', 'PEMVIS25', 'PEMEB25'];

interface TargetClassInfo {
  id: string;
  code: string;
  name: string;
}

const STUDENTS: StudentSample[] = [
  { email: 'mhs21@mhs.unesa.ac.id', nim: '24050974021', name: 'Ulfa Maulida Sari',      password: 'Mahasiswa123!' },
  { email: 'mhs22@mhs.unesa.ac.id', nim: '24050974022', name: 'Vicky Ardiansyah',        password: 'Mahasiswa123!' },
  { email: 'mhs23@mhs.unesa.ac.id', nim: '24050974023', name: 'Wulandari Kusuma Putri',  password: 'Mahasiswa123!' },
  { email: 'mhs24@mhs.unesa.ac.id', nim: '24050974024', name: 'Yoga Prasetyo Nugroho',   password: 'Mahasiswa123!' },
  { email: 'mhs25@mhs.unesa.ac.id', nim: '24050974025', name: 'Zahra Aulia Rahmawati',   password: 'Mahasiswa123!' },
];

async function findTargetClass(
  db: FirebaseFirestore.Firestore,
  code: string
): Promise<{ id: string; name: string } | null> {
  const codeDoc = await db.collection('class_codes').doc(code).get();
  if (codeDoc.exists && codeDoc.data()?.class_id) {
    const classId = codeDoc.data()!.class_id as string;
    const classDoc = await db.collection('classes').doc(classId).get();
    if (classDoc.exists) {
      return { id: classId, name: classDoc.data()?.name || code };
    }
  }

  const querySnap = await db.collection('classes').where('code', '==', code).limit(1).get();
  if (!querySnap.empty) {
    const doc = querySnap.docs[0];
    return { id: doc.id, name: doc.data()?.name || code };
  }

  return null;
}

async function main() {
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

  const { db, auth, FieldValue } = await import('../lib/firebaseAdmin');
  const { bootstrapUser } = await import('../lib/bootstrapUser');

  console.log('\n========================================================');
  console.log(`🚀 Memulai Provisioning 5 Akun Mahasiswa Batch 2 (${projectId})`);
  console.log(`🎯 Target Kelas: ${TARGET_CLASS_CODES.join(', ')}`);
  console.log('========================================================\n');

  // Temukan semua kelas target
  const targetClasses: TargetClassInfo[] = [];
  const missingClassCodes: string[] = [];

  for (const code of TARGET_CLASS_CODES) {
    const found = await findTargetClass(db, code);
    if (found) {
      targetClasses.push({ id: found.id, code, name: found.name });
      console.log(`✅ Kelas target ditemukan: "${found.name}" (ID: ${found.id}, Kode: ${code})`);
    } else {
      missingClassCodes.push(code);
      console.warn(`⚠️  Peringatan: Kelas dengan kode "${code}" tidak ditemukan di database.`);
    }
  }

  if (targetClasses.length === 0) {
    console.warn('\n⚠️  Tidak ada kelas target yang ditemukan. Auto-join ke kelas akan dilewati.\n');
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

  for (const [idx, student] of STUDENTS.entries()) {
    const indexLabel = `[${idx + 1}/${STUDENTS.length}]`;

    try {
      let userRecord: UserRecord;

      try {
        userRecord = await auth.getUserByEmail(student.email);
        await auth.updateUser(userRecord.uid, {
          displayName: student.name,
          password: student.password,
          emailVerified: true,
        });
        updatedCount++;
        process.stdout.write(
          `${indexLabel} [EXISTS]  ${student.email} (${student.name}, NIM: ${student.nim}) -> `
        );
      } catch (authErr: any) {
        if (authErr?.code === 'auth/user-not-found') {
          userRecord = await auth.createUser({
            email: student.email,
            password: student.password,
            displayName: student.name,
            emailVerified: true,
          });
          createdCount++;
          process.stdout.write(
            `${indexLabel} [CREATED] ${student.email} (${student.name}, NIM: ${student.nim}) -> `
          );
        } else {
          throw authErr;
        }
      }

      await auth.setCustomUserClaims(userRecord.uid, { role: 'USER' });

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

  // Update member_count pada setiap kelas target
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
        console.warn(`   ⚠️  Gagal memperbarui counter member_count untuk ${targetClass.code}:`, counterErr?.message);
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
  console.log('========================================================');
  console.log('\nDaftar Akun Batch 2:');
  for (const s of STUDENTS) {
    console.log(`  • ${s.email}  |  Password: ${s.password}  |  NIM: ${s.nim}`);
  }
  console.log('========================================================\n');
}

main().catch((err) => {
  console.error('\n❌ Fatal error during seeding:', err);
  process.exit(1);
});
