import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/ai_insight.dart';
import '../../domain/models/check_in.dart';

/// Persists local prototype check-ins and insights safely using [SharedPreferences].
class LocalStorageService {
  static const String _checkInsKey = 'pulsecare_entries_v2';
  static const String _insightKey = 'pulsecare_latest_insight_v2';

  Future<List<CheckIn>?> loadCheckIns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_checkInsKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;

      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CheckIn.fromJson)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCheckIns(List<CheckIn> checkIns) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(checkIns.map((e) => e.toJson()).toList());
    await prefs.setString(_checkInsKey, payload);
  }

  Future<AiInsight?> loadLatestInsight() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_insightKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AiInsight.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLatestInsight(AiInsight insight) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_insightKey, jsonEncode(insight.toJson()));
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_checkInsKey);
    await prefs.remove(_insightKey);
  }
}
