import 'package:geolocator/geolocator.dart';

enum LocationAccess {
  granted(''),
  denied('Permite la ubicación para EcoRutas en Ajustes.'),
  disabled('Activa la localización del dispositivo en Ajustes.'),
  unavailable('No se pudo comprobar el acceso a la ubicación.');

  const LocationAccess(this.message);

  final String message;

  static const positionSettings = LocationSettings(
    accuracy: LocationAccuracy.high,
    timeLimit: Duration(seconds: 12),
  );

  static Future<LocationAccess>? _pendingRequest;

  static Future<LocationAccess> check({bool request = true}) {
    if (!request) return _check(request: false);
    return _pendingRequest ??= _check(request: true).whenComplete(() {
      _pendingRequest = null;
    });
  }

  static Future<LocationAccess> _check({required bool request}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return disabled;

      var permission = await Geolocator.checkPermission();
      if (request && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return switch (permission) {
        LocationPermission.whileInUse || LocationPermission.always => granted,
        LocationPermission.denied || LocationPermission.deniedForever => denied,
        LocationPermission.unableToDetermine => unavailable,
      };
    } catch (_) {
      return unavailable;
    }
  }
}
