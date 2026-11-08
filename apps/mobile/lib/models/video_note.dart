import 'dart:convert';

class VideoNote {
  final String id;
  final int timestampSeconds;
  final String text;
  final DateTime createdAt;

  const VideoNote({
    required this.id,
    required this.timestampSeconds,
    required this.text,
    required this.createdAt,
  });

  String get formattedTimestamp {
    final m = (timestampSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (timestampSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestampSeconds': timestampSeconds,
      'text': text,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory VideoNote.fromMap(Map<String, dynamic> map) {
    return VideoNote(
      id: map['id'] as String? ?? '',
      timestampSeconds: (map['timestampSeconds'] as num?)?.toInt() ?? 0,
      text: map['text'] as String? ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory VideoNote.fromJson(String source) => VideoNote.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
