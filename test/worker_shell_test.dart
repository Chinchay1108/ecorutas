import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/features/worker/presentation/worker_shell_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'dummy_token',
      'account_type': 'trabajador',
      'active_mode': 'trabajador',
      'user_data': '{"id":1,"dni":"12345678","nombre_completo":"Carlos Ruiz","nombres":"Carlos","apellidos":"Ruiz","email":"carlos@ecorutas.pe","telefono":"987654321","tipo_personal":"Conductor","es_conductor":true}',
    });
    await SessionStorage.init();
  });

  testWidgets('WorkerShellScreen renders header and 3 pill tabs correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WorkerShellScreen(),
      ),
    );
    await tester.pump();

    // Validar cabecera institucional
    expect(find.text('EcoRutas'), findsOneWidget);
    expect(find.text('Portal Trabajador · Carlos Ruiz'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsOneWidget);

    // Validar las 3 píldoras de navegación
    expect(find.text('Mi Turno'), findsOneWidget);
    expect(find.text('Ruta'), findsOneWidget);
    expect(find.text('Notas'), findsOneWidget);

    // Validar que se puede alternar entre las pestañas
    await tester.tap(find.text('Notas'));
    await tester.pump();

    expect(find.text('BITÁCORA DE NOVEDADES DEL TURNO'), findsOneWidget);
    expect(find.text('Registrar Nueva Observación'), findsOneWidget);

    // Regresar a Mi Turno
    await tester.tap(find.text('Mi Turno'));
    await tester.pump();
  });
}
