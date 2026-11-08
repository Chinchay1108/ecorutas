import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/data/services/worker_service.dart';
import 'package:ecorutas/features/worker/presentation/tabs/worker_shift_tab.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'dummy_token',
      'account_type': 'trabajador',
      'active_mode': 'trabajador',
      'user_data': '{"id":1,"dni":"12345678","nombre_completo":"Carlos Ruiz","tipo_personal":"Conductor","es_conductor":true}',
    });
    await SessionStorage.init();
    WorkerService.shiftStatusNotifier.value = 'Pendiente';
  });

  test('SessionStorage correctly detects conductor and helper roles', () async {
    expect(SessionStorage.isDriver, isTrue);

    final helperUser = {
      'id': 2,
      'nombre_completo': 'Jorge Paredes',
      'tipo_personal': 'Ayudante',
      'es_conductor': false,
    };
    await SessionStorage.saveSession(
      token: 'token',
      accountType: 'trabajador',
      user: helperUser,
    );
    expect(SessionStorage.isDriver, isFalse);
  });

  testWidgets('WorkerShiftTab renders crew attendance and respects conductor role', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WorkerShiftTab(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify presence of crew attendance section
    expect(find.text('Cuadrilla asignada'), findsOneWidget);
    expect(find.text('Control de asistencia del equipo de trabajo'), findsOneWidget);

    // Verify crew members listed
    expect(find.text('Jorge Paredes'), findsOneWidget);
    expect(find.text('Ana Ramírez'), findsOneWidget);

    // Since conductor has not marked entrance yet, the button tells him to mark attendance first
    expect(find.text('Marca tu asistencia primero'), findsOneWidget);
  });

  testWidgets('WorkerShiftTab for Ayudante shows Esperando al Conductor', (WidgetTester tester) async {
    final helperUser = {
      'id': 2,
      'nombre_completo': 'Jorge Paredes',
      'tipo_personal': 'Ayudante',
      'es_conductor': false,
    };
    await SessionStorage.saveSession(
      token: 'token',
      accountType: 'trabajador',
      user: helperUser,
    );

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WorkerShiftTab(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Ayudante must see "Esperando al Conductor"
    expect(find.text('Esperando al Conductor'), findsWidgets);
  });
}
