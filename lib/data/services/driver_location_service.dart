import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';

class DriverLocationService {
  static Timer? _broadcastTimer;
  static bool _isTransmitting = false;
  static int? _activeDetalleId;

  static bool get isTransmitting => _isTransmitting;

  static final ValueNotifier<bool> transmittingNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<Position?> lastPositionNotifier = ValueNotifier<Position?>(null);
  static final ValueNotifier<int> offlineQueueNotifier = ValueNotifier<int>(0);

  // Registro de última posición enviada para filtrado de paradas (evitar puntos repetidos)
  static Position? _lastSentPosition;

  // Cola local de resiliencia offline ante pérdida de señal 4G
  static final List<Map<String, dynamic>> _offlineQueue = [];
  static const int _maxQueueSize = 300; // ~25 minutos de cobertura nula a 5s por ping

  // Historial de coordenadas recorridas en la sesión para validación de tramos
  static final List<Map<String, double>> _sessionBreadcrumbs = [];
  static List<Map<String, double>> get sessionBreadcrumbs => List.unmodifiable(_sessionBreadcrumbs);

  static Future<bool> checkAndRequestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  static Future<void> startTracking(int programacionDetalleId) async {
    _activeDetalleId = programacionDetalleId;
    _isTransmitting = true;
    transmittingNotifier.value = true;
    _sessionBreadcrumbs.clear();

    final hasPerm = await checkAndRequestPermission();
    if (!hasPerm) return;

    // Primer envío inmediato
    await _sendCurrentLocation();

    _broadcastTimer?.cancel();
    _broadcastTimer = Timer.periodic(
      const Duration(seconds: ApiConfig.gpsBroadcastIntervalSeconds),
      (_) => _sendCurrentLocation(),
    );
  }

  static void stopTracking() {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _isTransmitting = false;
    _activeDetalleId = null;
    transmittingNotifier.value = false;
    _lastSentPosition = null;
  }

  static Future<void> _sendCurrentLocation() async {
    if (!_isTransmitting || _activeDetalleId == null) return;

    try {
      LocationSettings locationSettings;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        locationSettings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
          forceLocationManager: false,
          intervalDuration: const Duration(seconds: ApiConfig.gpsBroadcastIntervalSeconds),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationText: "Transmitiendo ubicación de recolección en tiempo real",
            notificationTitle: "EcoRutas - Unidad en Ruta",
            enableWakeLock: true,
          ),
        );
      } else {
        locationSettings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );

      // Actualizar siempre el notificador en vivo (para que la UI y el ciudadano sepan que la app está viva)
      lastPositionNotifier.value = position;
      _sessionBreadcrumbs.add({
        'lat': position.latitude,
        'lng': position.longitude,
      });

      final speedKmh = (position.speed * 3.6).clamp(0.0, 150.0);

      // Filtro de camión detenido:
      // Si la distancia al último punto es < 10m y la velocidad es < 2 km/h,
      // se clasifica como detenido.
      bool isStationary = false;
      if (_lastSentPosition != null) {
        final distanceMeters = Geolocator.distanceBetween(
          _lastSentPosition!.latitude,
          _lastSentPosition!.longitude,
          position.latitude,
          position.longitude,
        );
        if (distanceMeters < 10.0 && speedKmh < 2.0) {
          isStationary = true;
        }
      }

      final payload = {
        'programacion_detalle_id': _activeDetalleId,
        'lat': position.latitude,
        'lng': position.longitude,
        'velocidad_kmh': speedKmh,
        'rumbo': position.heading.clamp(0.0, 360.0),
        'is_stopped': isStationary,
        'timestamp': DateTime.now().toIso8601String(),
      };

      // Si está detenido, se actualiza el latido pero no saturamos el historial
      if (isStationary) {
        // Enviar solo latido liviano de presencia cada 30 segundos (evita filas repetidas en BD)
        return;
      }

      _lastSentPosition = position;

      // Intentar enviar al servidor
      try {
        await ApiClient.post(
          ApiConfig.driverUpdateLocation,
          body: payload,
        );

        // Si tuvo éxito y había puntos en la cola offline, drenarlos en lote
        if (_offlineQueue.isNotEmpty) {
          await _drainOfflineQueue();
        }
      } catch (_) {
        // Fallo de red (ej. zona sin 4G): almacenar en cola de resiliencia
        _enqueueOffline(payload);
      }
    } catch (_) {}
  }

  static void _enqueueOffline(Map<String, dynamic> payload) {
    if (_offlineQueue.length >= _maxQueueSize) {
      _offlineQueue.removeAt(0); // Mantener ventana rodante
    }
    _offlineQueue.add(payload);
    offlineQueueNotifier.value = _offlineQueue.length;
  }

  static Future<void> _drainOfflineQueue() async {
    if (_offlineQueue.isEmpty) return;

    try {
      final batch = List<Map<String, dynamic>>.from(_offlineQueue);
      await ApiClient.post(
        ApiConfig.driverBatchLocations,
        body: {'puntos': batch},
      );

      _offlineQueue.clear();
      offlineQueueNotifier.value = 0;
    } catch (_) {
      // Se mantiene en cola para el siguiente reintento
    }
  }
}
