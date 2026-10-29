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

    final hasPerm = await checkAndRequestPermission();
    if (!hasPerm) return;

    // Primer envio inmediato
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
  }

  static Future<void> _sendCurrentLocation() async {
    if (!_isTransmitting || _activeDetalleId == null) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );

      lastPositionNotifier.value = position;

      await ApiClient.post(
        ApiConfig.driverUpdateLocation,
        body: {
          'programacion_detalle_id': _activeDetalleId,
          'lat': position.latitude,
          'lng': position.longitude,
          'velocidad_kmh': (position.speed * 3.6).clamp(0, 150),
          'rumbo': position.heading.clamp(0, 360),
        },
      );
    } catch (_) {}
  }
}
