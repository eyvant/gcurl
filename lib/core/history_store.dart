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

  Future<void> save(List<HistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = entries.take(maxEntries).map((e) => e.toJson()).toList();
    await prefs.setString(_key, jsonEncode(trimmed));
  }
}
