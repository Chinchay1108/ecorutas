import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/session_storage.dart';
import '../models/auth_user.dart';

class AuthService {
  static Future<AuthResponse> login({
    required String identificador,
    required String password,
  }) async {
    final response = await ApiClient.post(
      ApiConfig.login,
      body: {
        'identificador': identificador.trim(),
        'password': password,
      },
    );

    final authResp = AuthResponse.fromJson(response);

    await SessionStorage.saveSession(
      token: authResp.token,
      accountType: authResp.accountType,
      user: authResp.user.toJson(),
    );

    // Registrar token para notificaciones push en el sector asignado
    NotificationService.registerFcmToken(zonaId: authResp.user.zonaId);

    return authResp;
  }

  static Future<AuthResponse> registerCitizen({
    required String dni,
    required String nombres,
    required String apellidos,
    required String email,
    required String password,
    String? telefono,
    String? direccion,
    double? latitud,
    double? longitud,
    int? zonaId,
  }) async {
    final body = <String, dynamic>{
      'dni': dni.trim(),
      'nombres': nombres.trim(),
      'apellidos': apellidos.trim(),
      'email': email.trim(),
      'password': password,
    };
    if (telefono != null && telefono.isNotEmpty) body['telefono'] = telefono.trim();
    if (direccion != null && direccion.isNotEmpty) body['direccion'] = direccion.trim();
    if (latitud != null) body['latitud'] = latitud;
    if (longitud != null) body['longitud'] = longitud;
    if (zonaId != null) body['zona_id'] = zonaId;

    final response = await ApiClient.post(
      ApiConfig.registerCitizen,
      body: body,
    );

    final authResp = AuthResponse.fromJson(response);

    await SessionStorage.saveSession(
      token: authResp.token,
      accountType: authResp.accountType,
      user: authResp.user.toJson(),
    );

    // Registrar token para notificaciones push en el sector asignado
    NotificationService.registerFcmToken(zonaId: authResp.user.zonaId ?? zonaId);

    return authResp;
  }

  static Future<AuthUser?> getProfile() async {
    try {
      final response = await ApiClient.get(ApiConfig.profile);
      if (response['user'] != null) {
        return AuthUser.fromJson(response['user'] as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> logout() async {
    try {
      await ApiClient.post(ApiConfig.logout);
    } catch (_) {}
    await SessionStorage.clearSession();
  }
}
