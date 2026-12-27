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

  bool hasSession() {
    final token = getToken();
    return token != null && token.isNotEmpty;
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