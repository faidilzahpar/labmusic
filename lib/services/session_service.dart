import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class SessionService {
  static const _keyToken = 'labmusic_jwt_token';
  static const _keyUserId = 'labmusic_user_id';
  static const _keyUserName = 'labmusic_user_name';
  static const _keyUserEmail = 'labmusic_user_email';

  final SharedPreferences _prefs;

  const SessionService(this._prefs);

  String? getToken() => _prefs.getString(_keyToken);

  // Membaca waktu kedaluwarsa (exp) dari bagian payload token JWT
  DateTime? _tokenExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = json.decode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload['exp'];
      if (exp is! int) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp * 1000);
    } catch (e) {
      debugPrint('Error membaca token: $e');
      return null;
    }
  }

  bool isTokenExpired(String token) {
    final expiry = _tokenExpiry(token);
    // Token rusak atau sudah kedaluwarsa -> dianggap tidak login
    return expiry == null || DateTime.now().isAfter(expiry);
  }

  bool hasSession() {
    final token = getToken();
    if (token == null || token.isEmpty) return false;
    return !isTokenExpired(token);
  }

  UserModel? getCachedUser() {
    final id = _prefs.getString(_keyUserId);
    final name = _prefs.getString(_keyUserName);
    final email = _prefs.getString(_keyUserEmail);
    if (id == null || name == null || email == null) return null;
    return UserModel(id: id, name: name, email: email);
  }

  Future<void> saveSession({
    required String token,
    required UserModel user,
  }) async {
    await _prefs.setString(_keyToken, token);
    await _prefs.setString(_keyUserId, user.id);
    await _prefs.setString(_keyUserName, user.name);
    await _prefs.setString(_keyUserEmail, user.email);
  }

  Future<void> updateCachedUser(UserModel user) async {
    await _prefs.setString(_keyUserId, user.id);
    await _prefs.setString(_keyUserName, user.name);
    await _prefs.setString(_keyUserEmail, user.email);
  }

  Future<void> clearSession() async {
    await _prefs.remove(_keyToken);
    await _prefs.remove(_keyUserId);
    await _prefs.remove(_keyUserName);
    await _prefs.remove(_keyUserEmail);
  }
}