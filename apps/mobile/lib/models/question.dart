import 'package:cloud_firestore/cloud_firestore.dart';

enum QuestionType {
  multipleChoice('multiple_choice'),
  essay('essay');

  final String value;
  const QuestionType(this.value);

  static QuestionType fromString(String? val) {
    if (val == null) return QuestionType.multipleChoice;
    return QuestionType.values.firstWhere(
      (e) => e.value.toLowerCase() == val.toLowerCase(),
      orElse: () => QuestionType.multipleChoice,
    );
  }
}

/// Model soal untuk konsumsi client.
/// ATURAN KEAMANAN: Model ini TIDAK MEMUAT kunci jawaban atau penjelasan.
/// Kunci jawaban disimpan terisolasi di koleksi `answer_keys` yang hanya dapat diakses oleh server.
class Question {
  final String id;
  final String text;
  final QuestionType type;
  final List<String> options;
  final int points;
  final String tag;
  final int version;
  final bool deleted;
  final int orderIndex;
  final DateTime? createdAt;

  const Question({
    required this.id,
    required this.text,
    this.type = QuestionType.multipleChoice,
    this.options = const [],
    this.points = 10,
    this.tag = 'general',
    this.version = 1,
    this.deleted = false,
    this.orderIndex = 0,
    this.createdAt,
  });

  factory Question.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Question.fromMap(doc.data() ?? {}, id: doc.id);
  }

  factory Question.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawOptions = map['options'];
    final List<String> parsedOptions = [];
    if (rawOptions is List) {
      for (final opt in rawOptions) {
        if (opt != null) parsedOptions.add(opt.toString());
      }
    }

    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val);
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      return null;
    }

    final rawOrderIndex = map['order_index'] ?? map['orderIndex'];
    final int parsedOrderIndex = (rawOrderIndex is num) ? rawOrderIndex.toInt() : 0;

    return Question(
      id: id,
      text: map['text'] as String? ?? '',
      type: QuestionType.fromString(map['type'] as String?),
      options: parsedOptions,
      points: (map['points'] as num?)?.toInt() ?? 10,
      tag: map['tag'] as String? ?? 'general',
      version: (map['version'] as num?)?.toInt() ?? 1,
      deleted: map['deleted'] == true,
      orderIndex: parsedOrderIndex,
      createdAt: parseDate(map['created_at'] ?? map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'text': text,
      'type': type.value,
      'options': options,
      'points': points,
      'tag': tag,
      'version': version,
      'deleted': deleted,
      'order_index': orderIndex,
      if (createdAt != null) 'created_at': Timestamp.fromDate(createdAt!),
    };
  }

  Question copyWith({
    String? id,
    String? text,
    QuestionType? type,
    List<String>? options,
    int? points,
    String? tag,
    int? version,
    bool? deleted,
    int? orderIndex,
    DateTime? createdAt,
  }) {
    return Question(
      id: id ?? this.id,
      text: text ?? this.text,
      type: type ?? this.type,
      options: options ?? this.options,
      points: points ?? this.points,
      tag: tag ?? this.tag,
      version: version ?? this.version,
      deleted: deleted ?? this.deleted,
      orderIndex: orderIndex ?? this.orderIndex,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
