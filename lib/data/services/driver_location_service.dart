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

  // Registro de última posición enviada y hora del último envío
  static Position? _lastSentPosition;
  static DateTime? _lastSentTime;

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

  static Future<void> startTransmitting(int programacionDetalleId) => startTracking(programacionDetalleId);

  static Future<void> startTracking(int programacionDetalleId) async {
    _activeDetalleId = programacionDetalleId;
    _isTransmitting = true;
    transmittingNotifier.value = true;
    _sessionBreadcrumbs.clear();
    _lastSentPosition = null;
    _lastSentTime = null;

    final hasPerm = await checkAndRequestPermission();
    if (!hasPerm) {
      debugPrint('[GPS Tracker] Permiso de ubicación no otorgado.');
      return;
    }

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
    lastPositionNotifier.value = null;
    _lastSentPosition = null;
    _lastSentTime = null;
    _offlineQueue.clear();
    offlineQueueNotifier.value = 0;
  }

  static Future<void> _sendCurrentLocation() async {
    if (!_isTransmitting || _activeDetalleId == null) return;

    try {
      Position position;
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
            timeLimit: Duration(seconds: 5),
          );
        }

        position = await Geolocator.getCurrentPosition(locationSettings: locationSettings);
      } catch (err) {
        // Fallback inmediato si AndroidSettings falla por permisos de notificación o servicio
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 5),
        );
      }

      // Actualizar siempre el notificador en vivo (para que la UI y el mapa sepan que el GPS está activo)
      lastPositionNotifier.value = position;
      _sessionBreadcrumbs.add({
        'lat': position.latitude,
        'lng': position.longitude,
      });

      final speedKmh = (position.speed * 3.6).clamp(0.0, 150.0);

      // Filtro de camión detenido:
      // Si la distancia al último punto es < 10m y la velocidad es < 2 km/h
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

      final now = DateTime.now();

      // Si el camión está detenido (o en pruebas en escritorio), enviar latido cada 15 segundos para mantener vivo el camión en el mapa
      if (isStationary && _lastSentTime != null && now.difference(_lastSentTime!).inSeconds < 15) {
        return;
      }

      _lastSentPosition = position;
      _lastSentTime = now;

      final headingValue = position.heading.isNaN || position.heading < 0.0 ? 0.0 : position.heading.clamp(0.0, 360.0);

      final payload = {
        'programacion_detalle_id': _activeDetalleId,
        'lat': position.latitude,
        'lng': position.longitude,
        'velocidad_kmh': speedKmh,
        'rumbo': headingValue,
        'is_stopped': isStationary,
        'timestamp': now.toIso8601String(),
      };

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
      } on ApiException catch (e) {
        if (e.statusCode == 422 || e.statusCode == 403 || e.statusCode == 404) {
          debugPrint('[GPS Tracker] Recorrido finalizado o no en curso (${e.statusCode}). Deteniendo GPS.');
          stopTracking();
          return;
        }
        debugPrint('[GPS Tracker] Fallo envío al servidor, encolando offline: $e');
        _enqueueOffline(payload);
      } catch (e) {
        debugPrint('[GPS Tracker] Fallo envío al servidor, encolando offline: $e');
        _enqueueOffline(payload);
      }
    } catch (e) {
      debugPrint('[GPS Tracker] Error obteniendo posición GPS: $e');
    }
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
