import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/video_note.dart';

class VideoNotesService {
  final SharedPreferences? prefs;

  VideoNotesService({this.prefs});

  String _buildKey(String userId, String videoId) => 'video_notes_${userId}_$videoId';

  Future<SharedPreferences> _getPrefs() async {
    return prefs ?? await SharedPreferences.getInstance();
  }

  Future<List<VideoNote>> getNotes({
    required String userId,
    required String videoId,
  }) async {
    try {
      final prefs = await _getPrefs();
      final key = _buildKey(userId, videoId);
      final raw = prefs.getString(key);
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final list = decoded
          .map((item) => VideoNote.fromMap(item as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => a.timestampSeconds.compareTo(b.timestampSeconds));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNotes({
    required String userId,
    required String videoId,
    required List<VideoNote> notes,
  }) async {
    final prefs = await _getPrefs();
    final key = _buildKey(userId, videoId);
    final sorted = List<VideoNote>.from(notes)
      ..sort((a, b) => a.timestampSeconds.compareTo(b.timestampSeconds));
    final encoded = jsonEncode(sorted.map((n) => n.toMap()).toList());
    await prefs.setString(key, encoded);
  }

  Future<List<VideoNote>> addNote({
    required String userId,
    required String videoId,
    required VideoNote note,
  }) async {
    final current = await getNotes(userId: userId, videoId: videoId);
    current.add(note);
    await saveNotes(userId: userId, videoId: videoId, notes: current);
    return current;
  }

  Future<List<VideoNote>> deleteNote({
    required String userId,
    required String videoId,
    required String noteId,
  }) async {
    final current = await getNotes(userId: userId, videoId: videoId);
    current.removeWhere((n) => n.id == noteId);
    await saveNotes(userId: userId, videoId: videoId, notes: current);
    return current;
  }
}
