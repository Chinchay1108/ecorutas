import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage {
  static const String _keyToken = 'auth_token';
  static const String _keyAccountType = 'account_type';
  static const String _keyActiveMode = 'active_mode';
  static const String _keyUser = 'user_data';

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw StateError('SessionStorage no ha sido inicializado. Llame a SessionStorage.init() primero.');
    }
    return _prefs!;
  }

  static Future<void> saveSession({
    required String token,
    required String accountType,
    required Map<String, dynamic> user,
    String? activeMode,
  }) async {
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyAccountType, accountType);
    await prefs.setString(_keyActiveMode, activeMode ?? accountType);
    await prefs.setString(_keyUser, jsonEncode(user));
  }

  static String? get token => prefs.getString(_keyToken);

  static bool get isLoggedIn => token != null && token!.isNotEmpty;

  static String get accountType => prefs.getString(_keyAccountType) ?? 'ciudadano';

  static bool get isWorker => accountType == 'trabajador';

  static String get activeMode => prefs.getString(_keyActiveMode) ?? accountType;

  static Future<void> setActiveMode(String mode) async {
    await prefs.setString(_keyActiveMode, mode);
  }

  static Map<String, dynamic>? get user {
    final raw = prefs.getString(_keyUser);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearSession() async {
    await prefs.remove(_keyToken);
    await prefs.remove(_keyAccountType);
    await prefs.remove(_keyActiveMode);
    await prefs.remove(_keyUser);
  }
}
