import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/request_spec.dart';

/// Persists request history locally (most recent first).
class HistoryStore {
  static const _key = 'gcurl.history.v1';
  static const maxEntries = 200;

  Future<List<HistoryEntry>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .map((e) => HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Caps the list at [maxEntries], dropping the oldest unnamed entries first
  /// so that entries the user bothered to name are the last to go.
  static List<HistoryEntry> trim(List<HistoryEntry> entries) {
    if (entries.length <= maxEntries) return entries;
    final out = [...entries];
    for (var i = out.length - 1; i >= 0 && out.length > maxEntries; i--) {
      if (!out[i].isNamed) out.removeAt(i);
    }
    return out.length > maxEntries ? out.sublist(0, maxEntries) : out;
  }

  Future<void> save(List<HistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = trim(entries).map((e) => e.toJson()).toList();
    await prefs.setString(_key, jsonEncode(trimmed));
  }
}
