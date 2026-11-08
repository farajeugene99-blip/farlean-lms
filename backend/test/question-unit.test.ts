import saveQuestionHandler from '../api/_handlers/save-question';
import questionDispatcher from '../api/question';

interface MockResponse {
  statusCode: number;
  jsonData: any;
  headers: Record<string, string>;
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
      return this;
    },
  };
}

async function runQuestionUnitTests() {
  console.log('🚀 Memulai Test Suite Question Unit Logic...');

  let passed = 0;
  let failed = 0;

  async function test(name: string, fn: () => Promise<void>) {
    try {
      await fn();
      console.log(`  [PASS] ${name}`);
      passed++;
    } catch (err: any) {
      console.error(`  [FAIL] ${name}`);
      console.error(`     Error: ${err.message}`);
      failed++;
    }
  }

  // 1. GET request ditolak 405
  await test('1. GET /api/save-question mengembalikan 405 Method Not Allowed', async () => {
    const req: any = { method: 'GET', headers: {} };
    const res = createMockRes();
    await saveQuestionHandler(req, res as any);
    if (res.statusCode !== 405) throw new Error(`Expected 405, got ${res.statusCode}`);
  });

  // 2. POST tanpa token ditolak 401
  await test('2. POST /api/save-question tanpa token ditolak 401 Unauthorized', async () => {
    const req: any = { method: 'POST', headers: {}, body: {} };
    const res = createMockRes();
    await saveQuestionHandler(req, res as any);
    if (res.statusCode !== 401) throw new Error(`Expected 401, got ${res.statusCode}`);
  });

  // 3. Dispatcher question routes batch payload
  await test('3. questionDispatcher mengenali payload berisikan questions array', async () => {
    let routedToSave = false;
    const req: any = {
      method: 'POST',
      headers: {},
      url: '/api/question',
      body: {
        testId: 'test_123',
        questions: [{ text: 'Soal 1', options: ['A', 'B'], correct_option: 0 }],
      },
    };
    const res = createMockRes();
    // Dispatcher calls saveQuestionHandler which should return 401 Unauthorized (because no token), proving it routed to save-question
    await questionDispatcher(req, res as any);
    if (res.statusCode !== 401) throw new Error(`Expected 401 from save handler, got ${res.statusCode}`);
  });

  console.log(`\n========================================`);
  console.log(`QUESTION UNIT TEST SUMMARY: ${passed} PASSED, ${failed} FAILED`);
  console.log(`========================================\n`);

  if (failed > 0) {
    process.exit(1);
  }
}

runQuestionUnitTests().catch((err) => {
  console.error('Fatal question unit tests error:', err);
  process.exit(1);
});
