import attendanceHandler from '../api/_handlers/attendance';
import classesDispatcher from '../api/classes';
import { db, setTokenVerifier, resetTokenVerifier } from '../lib/firebaseAdmin';

interface MockResponse {
  statusCode: number;
  jsonData: any;
  headers: Record<string, string>;
  ended: boolean;
  status(code: number): MockResponse;
  json(data: any): MockResponse;
  setHeader(key: string, value: string): MockResponse;
  end(): MockResponse;
}

function createMockRes(): MockResponse {
  return {
    statusCode: 200,
    jsonData: null,
    headers: {},
    ended: false,
    status(code: number) {
      this.statusCode = code;
      return this;
    },
    json(data: any) {
      this.jsonData = data;
      return this;
    },
    setHeader(key: string, value: string) {
      this.headers[key.toLowerCase()] = value;
      return this;
    },
    end() {
      this.ended = true;
      return this;
    },
  };
}

async function runAttendanceUnitTests() {
  console.log('🚀 Memulai Test Suite Attendance & Dispatcher Endpoint...');

  let passed = 0;
  let failed = 0;

  async function test(name: string, fn: () => Promise<void>) {
    try {
      await fn();
      console.log(`  [PASS] ${name}`);
      passed++;
    } catch (e: any) {
      console.error(`  [FAIL] ${name}: ${e.message}`);
      failed++;
    }
  }

  // ==========================================
  // A. PENGUJIAN DISPATCHER /api/classes
  // ==========================================
  await test('1. Dispatcher /api/classes mendispatch request __action=attendance ke attendanceHandler', async () => {
    const req: any = {
      method: 'POST',
      url: '/api/classes?__action=attendance',
      query: { __action: 'attendance' },
      headers: {},
      body: {},
    };
    const res = createMockRes();
    await classesDispatcher(req, res as any);
    // Karena tanpa auth token, attendanceHandler mengembalikan 401
    if (res.statusCode !== 401) {
      throw new Error(`Expected 401 from attendanceHandler, got ${res.statusCode}`);
    }
  });

  await test('2. Dispatcher /api/classes mendispatch request url "/api/attendance" ke attendanceHandler', async () => {
    const req: any = {
      method: 'POST',
      url: '/api/attendance',
      query: {},
      headers: {},
      body: {},
    };
    const res = createMockRes();
    await classesDispatcher(req, res as any);
    if (res.statusCode !== 401) {
      throw new Error(`Expected 401 from attendanceHandler, got ${res.statusCode}`);
    }
  });

  await test('3. Dispatcher /api/classes mendispatch POST berbody sessionCode ke attendanceHandler', async () => {
    const req: any = {
      method: 'POST',
      url: '/api/classes',
      query: {},
      headers: {},
      body: { sessionCode: 'ABC123' },
    };
    const res = createMockRes();
    await classesDispatcher(req, res as any);
    if (res.statusCode !== 401) {
      throw new Error(`Expected 401, got ${res.statusCode}`);
    }
  });

  // ==========================================
  // B. PENGUJIAN ATTENDANCE HANDLER (VALIDASI HTTP & INPUT)
  // ==========================================
  await test('4. GET /api/attendance mengembalikan 405 Method Not Allowed', async () => {
    const req: any = { method: 'GET', query: {}, headers: {} };
    const res = createMockRes();
    await attendanceHandler(req, res as any);
    if (res.statusCode !== 405) throw new Error(`Expected 405, got ${res.statusCode}`);
  });

  await test('5. POST /api/attendance tanpa token ditolak dengan 401 Unauthorized', async () => {
    const req: any = { method: 'POST', query: {}, headers: {}, body: {} };
    const res = createMockRes();
    await attendanceHandler(req, res as any);
    if (res.statusCode !== 401) throw new Error(`Expected 401, got ${res.statusCode}`);
  });

  await test('6. POST /api/attendance dengan email belum diverifikasi ditolak 403 Forbidden', async () => {
    setTokenVerifier(async () => ({
      uid: 'unverified_student',
      email: 'student@farlean.edu',
      email_verified: false,
      role: 'USER',
    } as any));

    try {
      const req: any = {
        method: 'POST',
        query: {},
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'cls_1', meetingId: 'meet_1', sessionCode: 'ABC123' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 403) throw new Error(`Expected 403, got ${res.statusCode}`);
      if (!res.jsonData?.error?.toLowerCase().includes('verifikasi')) {
        throw new Error(`Expected error about verification, got: ${JSON.stringify(res.jsonData)}`);
      }
    } finally {
      resetTokenVerifier();
    }
  });

  await test('7. POST /api/attendance tanpa classId ditolak 400 Bad Request', async () => {
    setTokenVerifier(async () => ({
      uid: 'std_01',
      email: 'mhs@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { meetingId: 'meet_1', sessionCode: 'ABC123' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 400) throw new Error(`Expected 400, got ${res.statusCode}`);
      if (!res.jsonData?.error?.includes('classId')) {
        throw new Error(`Expected classId error, got: ${res.jsonData?.error}`);
      }
    } finally {
      resetTokenVerifier();
    }
  });

  await test('8. POST /api/attendance tanpa meetingId ditolak 400 Bad Request', async () => {
    setTokenVerifier(async () => ({
      uid: 'std_01',
      email: 'mhs@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'cls_1', sessionCode: 'ABC123' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 400) throw new Error(`Expected 400, got ${res.statusCode}`);
      if (!res.jsonData?.error?.includes('meetingId')) {
        throw new Error(`Expected meetingId error, got: ${res.jsonData?.error}`);
      }
    } finally {
      resetTokenVerifier();
    }
  });

  await test('9. POST /api/attendance tanpa sessionCode dan sessionId ditolak 400 Bad Request', async () => {
    setTokenVerifier(async () => ({
      uid: 'std_01',
      email: 'mhs@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'cls_1', meetingId: 'meet_1' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 400) throw new Error(`Expected 400, got ${res.statusCode}`);
      if (!res.jsonData?.error?.includes('Kode sesi')) {
        throw new Error(`Expected session code error, got: ${res.jsonData?.error}`);
      }
    } finally {
      resetTokenVerifier();
    }
  });

  // ==========================================
  // C. PENGUJIAN BUSINESS LOGIC (MEMBERSHIP, SESI, DUPLIKASI, PENCATATAN)
  // ==========================================
  const originalCollection = db.collection.bind(db);

  await test('10. Mahasiswa bukan anggota aktif (status != active) ditolak 403 Forbidden', async () => {
    setTokenVerifier(async () => ({
      uid: 'student_inactive',
      email: 'inactive@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    // Mock db.collection
    (db as any).collection = (collName: string) => {
      if (collName === 'classes') {
        return {
          doc: (_classId: string) => ({
            collection: (subColl: string) => ({
              doc: (_memberId: string) => ({
                get: async () => ({
                  exists: true,
                  data: () => ({ status: 'pending' }), // bukan active
                }),
              }),
            }),
          }),
        };
      }
      return originalCollection(collName);
    };

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'class_a', meetingId: 'meeting_1', sessionCode: 'KODE99' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 403) throw new Error(`Expected 403, got ${res.statusCode}`);
      if (!res.jsonData?.error?.includes('anggota aktif')) {
        throw new Error(`Expected bukan anggota aktif error, got: ${res.jsonData?.error}`);
      }
    } finally {
      (db as any).collection = originalCollection;
      resetTokenVerifier();
    }
  });

  await test('11. Sesi QR tidak ditemukan mengembalikan 404 Not Found', async () => {
    setTokenVerifier(async () => ({
      uid: 'student_active',
      email: 'active@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    (db as any).collection = (collName: string) => {
      if (collName === 'classes') {
        return {
          doc: () => ({
            collection: () => ({
              doc: () => ({
                get: async () => ({
                  exists: true,
                  data: () => ({ status: 'active', display_name: 'Budi' }),
                }),
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance_sessions') {
        return {
          doc: () => ({
            get: async () => ({ exists: false, data: () => null }),
          }),
          where: () => ({
            where: () => ({
              where: () => ({
                where: () => ({
                  limit: () => ({
                    get: async () => ({ empty: true, docs: [] }),
                  }),
                }),
              }),
            }),
          }),
        };
      }
      return originalCollection(collName);
    };

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'class_a', meetingId: 'meeting_1', sessionCode: 'INVALID' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 404) throw new Error(`Expected 404, got ${res.statusCode}`);
    } finally {
      (db as any).collection = originalCollection;
      resetTokenVerifier();
    }
  });

  await test('12. Sesi QR yang sudah kedaluwarsa (expired) ditolak 400 Bad Request', async () => {
    setTokenVerifier(async () => ({
      uid: 'student_active',
      email: 'active@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    (db as any).collection = (collName: string) => {
      if (collName === 'classes') {
        return {
          doc: () => ({
            collection: () => ({
              doc: () => ({
                get: async () => ({
                  exists: true,
                  data: () => ({ status: 'active', display_name: 'Budi' }),
                }),
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance_sessions') {
        return {
          doc: () => ({
            get: async () => ({
              exists: true,
              data: () => ({
                class_id: 'class_a',
                meeting_id: 'meeting_1',
                is_active: true,
                expires_at: { toMillis: () => Date.now() - 60000 }, // Expired 1 menit lalu
              }),
            }),
          }),
        };
      }
      return originalCollection(collName);
    };

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'class_a', meetingId: 'meeting_1', sessionId: 'ses_expired' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 400) throw new Error(`Expected 400, got ${res.statusCode}`);
      if (!res.jsonData?.error?.includes('kedaluwarsa')) {
        throw new Error(`Expected kedaluwarsa error, got: ${res.jsonData?.error}`);
      }
    } finally {
      (db as any).collection = originalCollection;
      resetTokenVerifier();
    }
  });

  await test('13. Absensi yang sudah tercatat sebelumnya mengembalikan alreadyRecorded: true', async () => {
    setTokenVerifier(async () => ({
      uid: 'student_active',
      email: 'active@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    (db as any).collection = (collName: string) => {
      if (collName === 'classes') {
        return {
          doc: () => ({
            collection: () => ({
              doc: () => ({
                get: async () => ({
                  exists: true,
                  data: () => ({ status: 'active', display_name: 'Budi' }),
                }),
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance_sessions') {
        return {
          doc: () => ({
            get: async () => ({
              exists: true,
              data: () => ({
                class_id: 'class_a',
                meeting_id: 'meeting_1',
                is_active: true,
                expires_at: { toMillis: () => Date.now() + 600000 },
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance') {
        return {
          doc: () => ({
            get: async () => ({
              exists: true,
              data: () => ({
                status: 'hadir',
                attendance_method: 'qr',
              }),
            }),
          }),
        };
      }
      return originalCollection(collName);
    };

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'class_a', meetingId: 'meeting_1', sessionId: 'ses_valid' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 200) throw new Error(`Expected 200, got ${res.statusCode}`);
      if (res.jsonData?.alreadyRecorded !== true) {
        throw new Error(`Expected alreadyRecorded true, got: ${JSON.stringify(res.jsonData)}`);
      }
    } finally {
      (db as any).collection = originalCollection;
      resetTokenVerifier();
    }
  });

  await test('14. Pencatatan absensi baru berhasil disimpan ke Firestore dengan status hadir', async () => {
    setTokenVerifier(async () => ({
      uid: 'student_active',
      email: 'active@farlean.edu',
      email_verified: true,
      role: 'USER',
    } as any));

    let savedData: any = null;

    (db as any).collection = (collName: string) => {
      if (collName === 'classes') {
        return {
          doc: () => ({
            collection: () => ({
              doc: () => ({
                get: async () => ({
                  exists: true,
                  data: () => ({ status: 'active', display_name: 'Budi Santoso' }),
                }),
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance_sessions') {
        return {
          doc: () => ({
            get: async () => ({
              exists: true,
              data: () => ({
                class_id: 'class_a',
                meeting_id: 'meeting_1',
                is_active: true,
                expires_at: { toMillis: () => Date.now() + 600000 },
              }),
            }),
          }),
        };
      }
      if (collName === 'attendance') {
        return {
          doc: (docId: string) => ({
            get: async () => ({ exists: false }),
            set: async (data: any) => {
              savedData = { docId, ...data };
            },
          }),
        };
      }
      return originalCollection(collName);
    };

    try {
      const req: any = {
        method: 'POST',
        headers: { authorization: 'Bearer dummy_token' },
        body: { classId: 'class_a', meetingId: 'meeting_1', sessionId: 'ses_valid' },
      };
      const res = createMockRes();
      await attendanceHandler(req, res as any);
      if (res.statusCode !== 200) throw new Error(`Expected 200, got ${res.statusCode}`);
      if (res.jsonData?.success !== true || res.jsonData?.alreadyRecorded !== false) {
        throw new Error(`Expected success true and alreadyRecorded false, got: ${JSON.stringify(res.jsonData)}`);
      }
      if (!savedData || savedData.status !== 'hadir' || savedData.attendance_method !== 'qr') {
        throw new Error(`Firestore savedData invalid: ${JSON.stringify(savedData)}`);
      }
      if (savedData.docId !== 'meeting_1_student_active') {
        throw new Error(`Expected deterministic docId meeting_1_student_active, got: ${savedData.docId}`);
      }
    } finally {
      (db as any).collection = originalCollection;
      resetTokenVerifier();
    }
  });

  console.log(`\n========================================`);
  console.log(`ATTENDANCE TEST SUMMARY: ${passed} PASSED, ${failed} FAILED`);
  console.log(`========================================\n`);

  if (failed > 0) process.exit(1);
}

runAttendanceUnitTests().catch((e) => {
  console.error('Fatal test error:', e);
  process.exit(1);
});
