import 'dart:convert';
import 'dart:math';

class QuestionDraftItem {
  final String qid;
  final String text;
  final List<String> options;
  final int correctOptionIndex;
  final int points;
  final String? explanation;

  QuestionDraftItem({
    String? qid,
    required this.text,
    required this.options,
    required this.correctOptionIndex,
    this.points = 10,
    this.explanation,
  }) : qid = (qid != null && qid.trim().isNotEmpty) ? qid.trim() : generateClientQid();

  static String generateClientQid() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final rnd = Random().nextInt(900000) + 100000;
    return 'q_${now}_$rnd';
  }

  Map<String, dynamic> toMap() {
    return {
      'qid': qid,
      'text': text,
      'options': options,
      'correct_option': correctOptionIndex,
      'points': points,
      if (explanation != null && explanation!.trim().isNotEmpty) 'explanation': explanation!.trim(),
    };
  }

  QuestionDraftItem copyWith({
    String? qid,
    String? text,
    List<String>? options,
    int? correctOptionIndex,
    int? points,
    String? explanation,
  }) {
    return QuestionDraftItem(
      qid: qid ?? this.qid,
      text: text ?? this.text,
      options: options ?? this.options,
      correctOptionIndex: correctOptionIndex ?? this.correctOptionIndex,
      points: points ?? this.points,
      explanation: explanation ?? this.explanation,
    );
  }
}

class BulkParseResult {
  final List<QuestionDraftItem> questions;
  final List<String> errors;

  const BulkParseResult({
    required this.questions,
    required this.errors,
  });

  bool get isValid => errors.isEmpty && questions.isNotEmpty;
  bool get hasErrors => errors.isNotEmpty;
  bool get hasQuestions => questions.isNotEmpty;
}

class QuestionBulkParser {
  static const String sampleAikenTemplate = '''1. Protokol apa yang bekerja pada Layer 4 (Transport) OSI model?
A. IP
B. TCP
C. ARP
D. HTTP
KUNCI: B
PEMBAHASAN: TCP dan UDP beroperasi pada Transport Layer (Layer 4).

2. Perhatikan potongan kode berikut:
def jumlah(a, b):
    return a + b
print(jumlah(3, 4))
Berapakah output dari kode di atas?
A. 34
B. 7
C. 12
D. Error
ANSWER: B''';

  static const String sampleJsonTemplate = '''[
  {
    "text": "Berapakah panjang alamat IPv4 dalam satuan bit?",
    "options": ["16 bit", "32 bit", "48 bit", "64 bit", "128 bit"],
    "correctIndex": 1,
    "points": 10,
    "explanation": "IPv4 menggunakan pengalamatan 32 bit, sedangkan IPv6 menggunakan 128 bit."
  },
  {
    "text": "Manakah di bawah ini yang merupakan topologi fisik jaringan?",
    "options": ["Star", "Ethernet", "TCP/IP", "HTTP"],
    "correctIndex": 0,
    "points": 10
  }
]''';

  /// Parser otomatis: mendeteksi format JSON atau Aiken berdasarkan konten awal
  static BulkParseResult parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return const BulkParseResult(questions: [], errors: ['Teks soal massal masih kosong.']);
    }

    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        return parseJson(trimmed);
      } catch (_) {
        // Jika JSON gagal di-decode, coba parse sebagai Aiken barangkali teks biasa
        final aikenResult = parseAiken(trimmed);
        if (aikenResult.hasQuestions) {
          return aikenResult;
        }
        return parseJson(trimmed);
      }
    }

    return parseAiken(trimmed);
  }

  /// Parser Aiken dengan dukungan multi-line question stem
  static BulkParseResult parseAiken(String rawText) {
    final lines = rawText.split(RegExp(r'\r?\n'));
    final List<QuestionDraftItem> questions = [];
    final List<String> errors = [];

    // Regex pengenal
    final optionRegex = RegExp(r'^[A-Ja-j][\.\)]\s*(.*)$');
    final answerRegex = RegExp(
      r'^(?:ANSWER|KUNCI|JAWABAN|ANSWER KEY|KUNCI JAWABAN)\s*[:=]\s*([A-Ja-j])',
      caseSensitive: false,
    );
    final explanationRegex = RegExp(
      r'^(?:PEMBAHASAN|EXPLANATION|PENJELASAN)\s*[:=]\s*(.*)$',
      caseSensitive: false,
    );
    final questionNumberPrefix = RegExp(
      r'^(?:(?:Soal|Pertanyaan|Question)\s*\d+[\.\:\)]\s*|\d+[\.\)]\s*)',
      caseSensitive: false,
    );

    List<String> stemLines = [];
    List<String> options = [];
    String? answerLetter;
    String? explanation;
    int questionCounter = 0;

    void finalizeCurrentQuestion() {
      // Jika semua kosong, abaikan (misal spasi kosong di awal file)
      if (stemLines.isEmpty && options.isEmpty && answerLetter == null) {
        return;
      }

      questionCounter++;
      final currentNum = questionCounter;

      // Bersihkan stem lines
      while (stemLines.isNotEmpty && stemLines.first.trim().isEmpty) {
        stemLines.removeAt(0);
      }
      while (stemLines.isNotEmpty && stemLines.last.trim().isEmpty) {
        stemLines.removeLast();
      }

      var fullStem = stemLines.join('\n').trim();
      // Hapus awalan nomor pada baris pertama teks soal jika ada (misal "1. ", "Soal 1: ")
      fullStem = fullStem.replaceFirst(questionNumberPrefix, '').trim();

      if (fullStem.isEmpty) {
        errors.add('Soal #$currentNum: Teks pertanyaan tidak ditemukan.');
        return;
      }

      if (options.length < 2) {
        errors.add('Soal #$currentNum: Pilihan jawaban minimal 2 opsi (A dan B). Terdeteksi ${options.length} opsi.');
        return;
      }

      if (options.length > 10) {
        errors.add('Soal #$currentNum: Pilihan jawaban maksimal 10 opsi. Terdeteksi ${options.length} opsi.');
        return;
      }

      if (answerLetter == null) {
        errors.add('Soal #$currentNum: Kunci jawaban (KUNCI: [A-E] atau ANSWER: [A-E]) tidak ditemukan.');
        return;
      }

      final charCode = answerLetter!.toUpperCase().codeUnitAt(0);
      final optionIndex = charCode - 'A'.codeUnitAt(0);

      if (optionIndex < 0 || optionIndex >= options.length) {
        final maxLetter = String.fromCharCode('A'.codeUnitAt(0) + options.length - 1);
        errors.add(
          'Soal #$currentNum: Kunci jawaban "$answerLetter" tidak valid. Pilihan yang tersedia: A–$maxLetter.',
        );
        return;
      }

      questions.add(
        QuestionDraftItem(
          text: fullStem,
          options: List.unmodifiable(options),
          correctOptionIndex: optionIndex,
          explanation: explanation,
        ),
      );
    }

    void resetBlock() {
      stemLines = [];
      options = [];
      answerLetter = null;
      explanation = null;
    }

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();

      // Baris kosong
      if (trimmed.isEmpty) {
        // Jika sudah membaca jawaban ATAU sudah membaca opsi, baris kosong menandai akhir soal saat ini
        if (answerLetter != null || options.isNotEmpty) {
          finalizeCurrentQuestion();
          resetBlock();
        } else if (stemLines.isNotEmpty && options.isEmpty) {
          // Pertahankan baris kosong di dalam stem jika berada di tengah paragraf/kode
          stemLines.add('');
        }
        continue;
      }

      // 1. Cek Kunci Jawaban
      final answerMatch = answerRegex.firstMatch(trimmed);
      if (answerMatch != null) {
        answerLetter = answerMatch.group(1);
        continue;
      }

      // 2. Cek Penjelasan / Pembahasan
      final explMatch = explanationRegex.firstMatch(trimmed);
      if (explMatch != null) {
        explanation = explMatch.group(1)?.trim();
        continue;
      }

      // 3. Cek Opsi Jawaban (A., B., A), B), dsb)
      final optionMatch = optionRegex.firstMatch(trimmed);
      if (optionMatch != null) {
        // Jika sebelumnya sudah ada jawaban dan sekarang menemukan opsi baru,
        // berarti soal sebelumnya lupa dipisahkan baris kosong
        if (answerLetter != null) {
          finalizeCurrentQuestion();
          resetBlock();
        }
        final optText = optionMatch.group(1)?.trim() ?? '';
        options.add(optText);
        continue;
      }

      // 4. Jika baris ini bukan opsi/kunci:
      final looksLikeNewQuestion = questionNumberPrefix.hasMatch(trimmed);

      if (answerLetter != null || (options.isNotEmpty && looksLikeNewQuestion)) {
        // Soal sebelumnya selesai (karena ada kunci, atau ada awalan nomor soal baru setelah opsi)
        finalizeCurrentQuestion();
        resetBlock();
        stemLines.add(line);
      } else if (options.isNotEmpty) {
        // Jika sudah masuk opsi tetapi baris tidak berawalan A-E dan bukan nomor soal baru,
        // sambungkan ke opsi terakhir (dukungan multi-baris pada teks opsi)
        final lastIdx = options.length - 1;
        options[lastIdx] = '${options[lastIdx]} $trimmed'.trim();
      } else {
        // Masih bagian dari question stem (multi-line question stem)
        stemLines.add(line);
      }
    }

    // Finalisasi soal terakhir di akhir dokumen
    if (stemLines.isNotEmpty || options.isNotEmpty || answerLetter != null) {
      finalizeCurrentQuestion();
    }

    return BulkParseResult(questions: questions, errors: errors);
  }

  /// Parser format JSON (Array of Objects atau Object dengan field questions)
  static BulkParseResult parseJson(String rawText) {
    dynamic decoded;
    try {
      decoded = jsonDecode(rawText);
    } catch (e) {
      return BulkParseResult(
        questions: const [],
        errors: ['Format JSON tidak valid: $e'],
      );
    }

    List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['questions'] is List) {
      items = decoded['questions'] as List;
    } else if (decoded is Map<String, dynamic>) {
      items = [decoded];
    } else {
      return const BulkParseResult(
        questions: [],
        errors: ['JSON harus berupa array daftar soal atau objek dengan key "questions".'],
      );
    }

    if (items.isEmpty) {
      return const BulkParseResult(
        questions: [],
        errors: ['Daftar soal JSON kosong.'],
      );
    }

    final List<QuestionDraftItem> questions = [];
    final List<String> errors = [];

    for (int i = 0; i < items.length; i++) {
      final indexLabel = 'Soal #${i + 1}';
      final item = items[i];

      if (item is! Map) {
        errors.add('$indexLabel: Item soal harus berupa objek JSON.');
        continue;
      }

      final text = (item['text'] ?? item['question'] ?? item['stem'])?.toString().trim() ?? '';
      if (text.isEmpty) {
        errors.add('$indexLabel: Teks pertanyaan ("text" / "question") tidak boleh kosong.');
        continue;
      }

      final rawOptions = item['options'] ?? item['choices'] ?? item['answers'];
      if (rawOptions is! List || rawOptions.length < 2) {
        errors.add('$indexLabel: Pilihan jawaban ("options") harus berupa list dengan minimal 2 opsi.');
        continue;
      }

      final List<String> options = [];
      for (final opt in rawOptions) {
        final optStr = opt?.toString().trim() ?? '';
        if (optStr.isNotEmpty) {
          options.add(optStr);
        }
      }

      if (options.length < 2) {
        errors.add('$indexLabel: Minimal 2 opsi jawaban tidak boleh kosong.');
        continue;
      }

      int? correctIndex;
      final rawCorrect = item['correctIndex'] ?? item['correct_option'] ?? item['correctOption'] ?? item['answer'];

      if (rawCorrect is num) {
        correctIndex = rawCorrect.toInt();
      } else if (rawCorrect is String) {
        final trimmed = rawCorrect.trim();
        final parsedNum = int.tryParse(trimmed);
        if (parsedNum != null) {
          correctIndex = parsedNum;
        } else if (trimmed.length == 1) {
          // Huruf misal "A", "B", "C"
          final charCode = trimmed.toUpperCase().codeUnitAt(0);
          final letterIndex = charCode - 'A'.codeUnitAt(0);
          if (letterIndex >= 0 && letterIndex < options.length) {
            correctIndex = letterIndex;
          }
        }
      }

      if (correctIndex == null || correctIndex < 0 || correctIndex >= options.length) {
        errors.add('$indexLabel: Indeks kunci jawaban tidak valid (harus 0 hingga ${options.length - 1} atau huruf A–E).');
        continue;
      }

      final pointsRaw = item['points'];
      final points = (pointsRaw is num && pointsRaw > 0) ? pointsRaw.toInt() : 10;
      final explanation = item['explanation']?.toString().trim();
      final qid = item['qid']?.toString().trim();

      questions.add(
        QuestionDraftItem(
          qid: qid,
          text: text,
          options: List.unmodifiable(options),
          correctOptionIndex: correctIndex,
          points: points,
          explanation: explanation,
        ),
      );
    }

    return BulkParseResult(questions: questions, errors: errors);
  }
}
