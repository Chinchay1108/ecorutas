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

  static bool get isDriver {
    final u = user;
    if (u == null) return true;
    final tipo = (u['tipo_personal'] ?? u['rol'] ?? u['cargo'] ?? '').toString().toLowerCase();
    return u['es_conductor'] == true || tipo.contains('conductor') || tipo.contains('chofer');
  }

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

  static String? get userName {
    final u = user;
    if (u == null) return null;
    return u['nombre']?.toString() ?? u['name']?.toString();
  }

  static int? get userId {
    final u = user;
    if (u == null) return null;
    return u['id'] as int?;
  }

  static int? get userZoneId {
    final u = user;
    if (u == null) return null;
    return u['zona_id'] as int?;
  }

  static String? get userZoneNombre {
    final u = user;
    if (u == null) return null;
    return u['zona_nombre']?.toString();
  }

  static double? get userLat {
    final u = user;
    if (u == null) return null;
    final val = u['latitud'] ?? u['lat'];
    return (val as num?)?.toDouble();
  }

  static double? get userLng {
    final u = user;
    if (u == null) return null;
    final val = u['longitud'] ?? u['lng'];
    return (val as num?)?.toDouble();
  }

  static Future<void> updateUserLocation(double lat, double lng) async {
    final u = user ?? <String, dynamic>{};
    u['latitud'] = lat;
    u['longitud'] = lng;
    await prefs.setString(_keyUser, jsonEncode(u));
  }

  static Future<void> updateUserZone({required int zonaId, required String zonaNombre}) async {
    final u = user ?? <String, dynamic>{};
    u['zona_id'] = zonaId;
    u['zona_nombre'] = zonaNombre;
    await prefs.setString(_keyUser, jsonEncode(u));
  }

  static String get _todayDateStr => DateTime.now().toIso8601String().split('T').first;

  static bool get isAttendanceMarkedToday {
    final key = 'attendance_${userId ?? "u"}_$_todayDateStr';
    return prefs.getBool(key) ?? false;
  }

  static String? get attendanceMarkedTime {
    final key = 'attendance_time_${userId ?? "u"}_$_todayDateStr';
    return prefs.getString(key);
  }

  static Future<void> setAttendanceMarkedToday(bool marked, {String? hora}) async {
    final key = 'attendance_${userId ?? "u"}_$_todayDateStr';
    final keyTime = 'attendance_time_${userId ?? "u"}_$_todayDateStr';
    await prefs.setBool(key, marked);
    if (hora != null) {
      await prefs.setString(keyTime, hora);
    }
  }

  static Future<void> clearSession() async {
    await prefs.remove(_keyToken);
    await prefs.remove(_keyAccountType);
    await prefs.remove(_keyActiveMode);
    await prefs.remove(_keyUser);
  }
}
