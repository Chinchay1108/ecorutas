import 'dart:async';

import 'package:ecorutas/core/services/location_access.dart';
import 'package:ecorutas/data/services/driver_location_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const geolocator = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    DriverLocationService.stopTracking();
    messenger.setMockMethodCallHandler(geolocator, null);
  });

  test('Concurrent location checks share one permission request', () async {
    final prompt = Completer<int>();
    final promptShown = Completer<void>();
    var requests = 0;
    messenger.setMockMethodCallHandler(geolocator, (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return true;
        case 'checkPermission':
          return 0;
        case 'requestPermission':
          requests++;
          if (!promptShown.isCompleted) promptShown.complete();
          return prompt.future;
        default:
          throw MissingPluginException(call.method);
      }
    });

    final map = LocationAccess.check();
    final route = LocationAccess.check();
    await promptShown.future;
    prompt.complete(2);

    expect(await map, LocationAccess.granted);
    expect(await route, LocationAccess.granted);
    expect(requests, 1);
  });

  test('Driver tracking stays inactive when location permission is denied', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(geolocator, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' => 1,
        _ => throw MissingPluginException(call.method),
      };
    });

    await DriverLocationService.startTracking(42);

    expect(DriverLocationService.isTransmitting, isFalse);
    expect(DriverLocationService.transmittingNotifier.value, isFalse);
    expect(calls, ['isLocationServiceEnabled', 'checkPermission']);
  });
}
