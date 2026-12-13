import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/cook_session.dart';

/// Persists the active cooking session (recipe + step) so cooking
/// can be resumed after leaving the app or navigating away.
class CookSessionRepository {
  static const String _key = 'sprout_active_cook_session';
  Future<void> _pendingWrite = Future.value();

  Future<void> _write(Future<void> Function(SharedPreferences) mutate) {
    final write = _pendingWrite.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await mutate(prefs);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return _pendingWrite;
  }

  Future<void> saveSession(CookSession session) => _write(
    (prefs) async => prefs.setString(_key, jsonEncode(session.toJson())),
  );

  Future<CookSession?> fetchSession() async {
    await _pendingWrite;
    String? raw;
    try {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_key);
    } catch (_) {
      return null;
    }
    if (raw == null || raw.isEmpty) return null;
    try {
      return CookSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await clearSession();
      return null;
    }
  }

  Future<void> clearSession() => _write((prefs) async => prefs.remove(_key));
}
