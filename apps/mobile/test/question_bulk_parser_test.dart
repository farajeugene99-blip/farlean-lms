import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/utils/question_bulk_parser.dart';

void main() {
  group('QuestionBulkParser Tests', () {
    test('Aiken: Single question with standard format parses properly', () {
      const raw = '''1. Apakah ibu kota negara Indonesia saat ini?
A. Surabaya
B. Jakarta
C. Bandung
D. Medan
KUNCI: B
PEMBAHASAN: Ibu kota negara Indonesia saat ini adalah Jakarta.''';

      final result = QuestionBulkParser.parseAiken(raw);

      expect(result.hasErrors, isFalse);
      expect(result.isValid, isTrue);
      expect(result.questions.length, equals(1));

      final q = result.questions.first;
      expect(q.text, equals('Apakah ibu kota negara Indonesia saat ini?'));
      expect(q.options, equals(['Surabaya', 'Jakarta', 'Bandung', 'Medan']));
      expect(q.correctOptionIndex, equals(1));
      expect(q.explanation, equals('Ibu kota negara Indonesia saat ini adalah Jakarta.'));
      expect(q.qid.startsWith('q_'), isTrue);
    });

    test('Aiken: Multi-line question stem (code snippet / config) is preserved', () {
      const raw = '''Perhatikan konfigurasi router Cisco berikut:
Router(config)# interface gigabitethernet 0/0
Router(config-if)# ip address 192.168.1.1 255.255.255.0
Router(config-if)# no shutdown

Perintah di atas digunakan untuk konfigurasi apa?
A. Mengaktifkan interface dengan IP address
B. Mengatur routing dynamic OSPF
C. Membuat access control list
D. Mengatur default gateway
ANSWER: A''';

      final result = QuestionBulkParser.parse(raw);

      expect(result.hasErrors, isFalse);
      expect(result.questions.length, equals(1));

      final q = result.questions.first;
      expect(
        q.text,
        equals(
          'Perhatikan konfigurasi router Cisco berikut:\n'
          'Router(config)# interface gigabitethernet 0/0\n'
          'Router(config-if)# ip address 192.168.1.1 255.255.255.0\n'
          'Router(config-if)# no shutdown\n\n'
          'Perintah di atas digunakan untuk konfigurasi apa?',
        ),
      );
      expect(q.options.length, equals(4));
      expect(q.correctOptionIndex, equals(0));
    });

    test('Aiken: Multiple questions with sample template parse completely', () {
      final result = QuestionBulkParser.parseAiken(QuestionBulkParser.sampleAikenTemplate);

      expect(result.hasErrors, isFalse);
      expect(result.questions.length, equals(2));

      // Soal 1
      expect(result.questions[0].text, equals('Protokol apa yang bekerja pada Layer 4 (Transport) OSI model?'));
      expect(result.questions[0].correctOptionIndex, equals(1)); // B
      expect(result.questions[0].explanation, contains('Transport Layer'));

      // Soal 2 (Multi-line code snippet)
      expect(result.questions[1].text, contains('def jumlah(a, b):'));
      expect(result.questions[1].text, contains('print(jumlah(3, 4))'));
      expect(result.questions[1].correctOptionIndex, equals(1)); // B
    });

    test('Aiken: Invalid question reporting (missing answer key, out-of-range option)', () {
      const raw = '''1. Soal tanpa kunci jawaban
A. Pilihan 1
B. Pilihan 2

2. Soal dengan kunci di luar jangkauan
A. Opsi A
B. Opsi B
KUNCI: D''';

      final result = QuestionBulkParser.parseAiken(raw);

      expect(result.hasErrors, isTrue);
      expect(result.errors.length, equals(2));
      expect(result.errors[0], contains('Kunci jawaban'));
      expect(result.errors[1], contains('Kunci jawaban "D" tidak valid'));
    });

    test('JSON: Standard array parsing with points and explanation', () {
      const jsonStr = '''[
  {
    "text": "Berapa hasil dari 2 pangkat 3?",
    "options": ["4", "6", "8", "16"],
    "correctIndex": 2,
    "points": 15,
    "explanation": "2 x 2 x 2 = 8"
  },
  {
    "question": "Protokol web terenkripsi adalah...",
    "choices": ["HTTP", "FTP", "HTTPS", "SMTP"],
    "answer": "C"
  }
]''';

      final result = QuestionBulkParser.parse(jsonStr);

      expect(result.hasErrors, isFalse);
      expect(result.questions.length, equals(2));

      expect(result.questions[0].text, equals('Berapa hasil dari 2 pangkat 3?'));
      expect(result.questions[0].correctOptionIndex, equals(2));
      expect(result.questions[0].points, equals(15));
      expect(result.questions[0].explanation, equals('2 x 2 x 2 = 8'));

      expect(result.questions[1].text, equals('Protokol web terenkripsi adalah...'));
      expect(result.questions[1].correctOptionIndex, equals(2)); // 'C' -> 2
      expect(result.questions[1].points, equals(10));
    });

    test('JSON: Invalid JSON returns informative error', () {
      const brokenJson = '[{"text": "Soal belum selesai"';

      final result = QuestionBulkParser.parseJson(brokenJson);
      expect(result.hasErrors, isTrue);
      expect(result.errors.first, contains('Format JSON tidak valid'));
    });
  });
}
