import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/services/location_access.dart';

class DriverLocationService {
  static Timer? _broadcastTimer;
  static StreamSubscription<Position>? _positionSubscription;
  static bool _isTransmitting = false;
  static int? _activeDetalleId;
  static int _trackingSession = 0;
  static int? _sendingSession;
  static const _broadcastInterval = Duration(
    seconds: ApiConfig.gpsBroadcastIntervalSeconds,
  );

  static bool get isTransmitting => _isTransmitting;

  static final ValueNotifier<bool> transmittingNotifier = ValueNotifier<bool>(
    false,
  );
  static final ValueNotifier<Position?> lastPositionNotifier =
      ValueNotifier<Position?>(null);
  static final ValueNotifier<int> offlineQueueNotifier = ValueNotifier<int>(0);

  // Registro de última posición enviada y hora del último envío
  static Position? _lastSentPosition;
  static DateTime? _lastSentTime;

  // Cola local de resiliencia offline ante pérdida de señal 4G
  static final List<Map<String, dynamic>> _offlineQueue = [];
  static const int _maxQueueSize =
      300; // ~25 minutos de cobertura nula a 5s por ping

  // Historial de coordenadas recorridas en la sesión para validación de tramos
  static final List<Map<String, double>> _sessionBreadcrumbs = [];
  static List<Map<String, double>> get sessionBreadcrumbs =>
      List.unmodifiable(_sessionBreadcrumbs);

  static Future<bool> checkAndRequestPermission() async {
    return await LocationAccess.check() == LocationAccess.granted;
  }

  static Future<void> startTransmitting(int programacionDetalleId) =>
      startTracking(programacionDetalleId);

  static Future<void> startTracking(int programacionDetalleId) async {
    if (_activeDetalleId == programacionDetalleId) return;
    if (_activeDetalleId != null) stopTracking();
    _activeDetalleId = programacionDetalleId;
    final session = ++_trackingSession;

    final hasPerm = await checkAndRequestPermission();
    if (session != _trackingSession) return;
    if (!hasPerm) {
      _activeDetalleId = null;
      debugPrint('[GPS Tracker] Permiso de ubicación no otorgado.');
      return;
    }

    _sessionBreadcrumbs.clear();
    _isTransmitting = true;
    transmittingNotifier.value = true;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: AppleSettings(
              accuracy: LocationAccuracy.high,
              activityType: ActivityType.automotiveNavigation,
              pauseLocationUpdatesAutomatically: false,
              allowBackgroundLocationUpdates: true,
              showBackgroundLocationIndicator: true,
            ),
          ).listen(
            (position) =>
                unawaited(_sendCurrentLocation(session, position: position)),
            onError: (Object error) {
              debugPrint('[GPS Tracker] Error obteniendo posición GPS: $error');
              if (session == _trackingSession) stopTracking();
            },
          );
    } else {
      _broadcastTimer = Timer.periodic(
        _broadcastInterval,
        (_) => _sendCurrentLocation(session),
      );
      await _sendCurrentLocation(session);
    }
  }

  static void stopTracking() {
    _trackingSession++;
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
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

  static Future<void> _sendCurrentLocation(
    int session, {
    Position? position,
  }) async {
    if (session != _trackingSession || _sendingSession == session) return;
    if (position != null &&
        _lastSentTime != null &&
        DateTime.now().difference(_lastSentTime!) < _broadcastInterval) {
      return;
    }

    _sendingSession = session;
    try {
      position ??= await _readPosition();
      if (session != _trackingSession) return;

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
      if (isStationary &&
          _lastSentTime != null &&
          now.difference(_lastSentTime!).inSeconds < 15) {
        return;
      }

      _lastSentPosition = position;
      _lastSentTime = now;

      final headingValue = position.heading.isNaN || position.heading < 0.0
          ? 0.0
          : position.heading.clamp(0.0, 360.0);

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
        await ApiClient.post(ApiConfig.driverUpdateLocation, body: payload);

        // Si tuvo éxito y había puntos en la cola offline, drenarlos en lote
        if (session == _trackingSession && _offlineQueue.isNotEmpty) {
          await _drainOfflineQueue(session);
        }
      } on ApiException catch (e) {
        if (session != _trackingSession) return;
        if (e.statusCode == 422 || e.statusCode == 403 || e.statusCode == 404) {
          debugPrint(
            '[GPS Tracker] Recorrido finalizado o no en curso (${e.statusCode}). Deteniendo GPS.',
          );
          stopTracking();
          return;
        }
        debugPrint(
          '[GPS Tracker] Fallo envío al servidor, encolando offline: $e',
        );
        _enqueueOffline(payload);
      } catch (e) {
        if (session != _trackingSession) return;
        debugPrint(
          '[GPS Tracker] Fallo envío al servidor, encolando offline: $e',
        );
        _enqueueOffline(payload);
      }
    } catch (e) {
      debugPrint('[GPS Tracker] Error obteniendo posición GPS: $e');
    } finally {
      if (_sendingSession == session) _sendingSession = null;
    }
  }

  static Future<Position> _readPosition() async {
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 5),
    );
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
            intervalDuration: _broadcastInterval,
            timeLimit: settings.timeLimit,
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationText:
                  'Transmitiendo ubicación de recolección en tiempo real',
              notificationTitle: 'EcoRutas - Unidad en Ruta',
              enableWakeLock: true,
            ),
          ),
        );
      } catch (_) {}
    }
    return Geolocator.getCurrentPosition(locationSettings: settings);
  }

  static void _enqueueOffline(Map<String, dynamic> payload) {
    if (_offlineQueue.length >= _maxQueueSize) {
      _offlineQueue.removeAt(0); // Mantener ventana rodante
    }
    _offlineQueue.add(payload);
    offlineQueueNotifier.value = _offlineQueue.length;
  }

  static Future<void> _drainOfflineQueue(int session) async {
    if (_offlineQueue.isEmpty) return;

    try {
      final batch = List<Map<String, dynamic>>.from(_offlineQueue);
      await ApiClient.post(
        ApiConfig.driverBatchLocations,
        body: {'puntos': batch},
      );

      if (session == _trackingSession) {
        _offlineQueue.clear();
        offlineQueueNotifier.value = 0;
      }
    } catch (_) {
      // Se mantiene en cola para el siguiente reintento
    }
  }
}
