import 'package:flutter/foundation.dart';

enum ApiEnvironment {
  localAndroidEmulator,
  localIosSimulator,
  localLan,
  production,
}

class ApiConfig {
  // Entorno activo en modo desarrollo (debug)
  // En modo release (producción), siempre apuntará automáticamente a productionUrl
  static const ApiEnvironment currentEnvironment = ApiEnvironment.production;

  // URLs base por entorno
  static const String _localAndroidUrl = 'http://10.0.2.2:8000';
  static const String _localIosUrl = 'http://127.0.0.1:8000';
  static const String _localLanUrl = 'http://192.168.1.100:8000';
  static const String _productionUrl = 'https://freelance-ecorutas.jikwha.easypanel.host';

  static String get hostUrl {
    // Si la app corre en release (ej. en tu celular físico), usa la URL de producción
    if (kReleaseMode) {
      return _productionUrl;
    }

    switch (currentEnvironment) {
      case ApiEnvironment.localAndroidEmulator:
        return _localAndroidUrl;
      case ApiEnvironment.localIosSimulator:
        return _localIosUrl;
      case ApiEnvironment.localLan:
        return _localLanUrl;
      case ApiEnvironment.production:
        return _productionUrl;
    }
  }

  static String get baseUrl => '$hostUrl/api/v1';

  // Timeouts de red (en segundos)
  static const int connectTimeoutSeconds = 15;
  static const int receiveTimeoutSeconds = 15;

  // Intervalos de sincronizacion GPS y monitoreo (en segundos)
  static const int gpsBroadcastIntervalSeconds = 5;
  static const int citizenMapPollingIntervalSeconds = 5;

  // ---------------------------------------------------------------------------
  // 1. Autenticacion Unificada y Perfil (Ciudadano / Trabajador)
  // ---------------------------------------------------------------------------
  static String get login => '$baseUrl/auth/login';
  static String get registerCitizen => '$baseUrl/auth/register';
  static String get logout => '$baseUrl/auth/logout';
  static String get profile => '$baseUrl/auth/me';
  static String get updateProfile => '$baseUrl/auth/perfil';

  // ---------------------------------------------------------------------------
  // 2. Modulo Trabajador: Asistencias y Turnos Operativos Individuales
  // ---------------------------------------------------------------------------
  static String get workerAttendanceToday => '$baseUrl/trabajador/asistencia/estado-hoy';
  static String get workerMarkAttendance => '$baseUrl/trabajador/asistencia/marcar';
  static String get workerAttendanceHistory => '$baseUrl/trabajador/asistencia/historial';

  static String get workerShiftToday => '$baseUrl/trabajador/turno/hoy';
  static String get workerStartShift => '$baseUrl/trabajador/turno/iniciar';
  static String get workerFinishShift => '$baseUrl/trabajador/turno/finalizar';
  static String get workerSchedules => '$baseUrl/trabajador/programaciones';

  // ---------------------------------------------------------------------------
  // 3. Modulo Conductor: Seguimiento GPS del Camion Recolector
  // ---------------------------------------------------------------------------
  static String get driverUpdateLocation => '$baseUrl/conductor/ubicacion';
  static String get driverBatchLocations => '$baseUrl/conductor/ubicacion/lote';
  static String get driverRouteStatus => '$baseUrl/conductor/recorrido/estado';

  // ---------------------------------------------------------------------------
  // 4. Modulo Ciudadano: Deteccion de Zona por GPS, Horarios y Camiones en Vivo
  // ---------------------------------------------------------------------------
  static String get citizenZones => '$baseUrl/ciudadano/zonas';
  static String citizenDetectZone(double lat, double lng) =>
      '$baseUrl/ciudadano/zonas/detectar?lat=$lat&lng=$lng';
  static String get citizenSchedules => '$baseUrl/ciudadano/horarios';
  static String citizenZoneScheduleDetail(int zonaId) =>
      '$baseUrl/ciudadano/horarios/zona/$zonaId';
  static String get citizenActiveTrucks => '$baseUrl/ciudadano/camiones-activos';
  static String citizenTruckDetail(int programacionDetalleId) =>
      '$baseUrl/ciudadano/camiones-activos/$programacionDetalleId';

  // ---------------------------------------------------------------------------
  // 5. Comunidad Vecinal (Muro de Reportes y Avisos Ciudadanos)
  // ---------------------------------------------------------------------------
  static String get citizenCommunity => '$baseUrl/ciudadano/comunidad';
  static String citizenCommunityLike(int id) => '$baseUrl/ciudadano/comunidad/$id/like';

  // ---------------------------------------------------------------------------
  // 6. Incidencias Operativas en Ruta (Trabajador / Cuadrilla)
  // ---------------------------------------------------------------------------
  static String get workerIncidents => '$baseUrl/trabajador/incidencias';

  // ---------------------------------------------------------------------------
  // 7. Push Notifications y Registro de Tokens FCM
  // ---------------------------------------------------------------------------
  static String get fcmRegisterToken => '$baseUrl/fcm/token';
}
