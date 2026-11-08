import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/data/models/worker_incident_model.dart';
import 'package:ecorutas/data/services/worker_incident_service.dart';
import 'package:ecorutas/features/worker/presentation/screens/worker_route_audit_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStorage.init();
  });

  test('WorkerIncident model handles both new and legacy formats', () {
    final inc1 = WorkerIncident(
      id: 'inc-1',
      tipo: 'Obstáculo vial',
      descripcion: 'Vía cerrada por fiesta patronal',
      hora: '10:30 AM',
    );
    expect(inc1.tag, 'Obstáculo vial');
    expect(inc1.text, 'Vía cerrada por fiesta patronal');
    expect(inc1.photo, false);

    final inc2 = WorkerIncident(
      id: 2,
      author: 'Carlos Ruiz',
      text: 'Obras en la pista',
      tag: 'Obstáculo vial',
      route: 'Calle Los Pinos',
      photo: true,
      critical: true,
      resolved: false,
    );
    expect(inc2.tipo, 'Obstáculo vial');
    expect(inc2.descripcion, 'Obras en la pista');
    expect(inc2.critical, true);

    WorkerIncidentService.addIncident(inc2);
    expect(WorkerIncidentService.incidents.first.id, 2);
  });

  testWidgets('WorkerRouteAuditScreen renders street segments and summary metrics', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final segments = [
      {'name': 'Av. Principal', 'distance': '1.2 km', 'status': 'done', 'issue': null},
      {'name': 'Calle Los Pinos', 'distance': '0.8 km', 'status': 'blocked', 'issue': 'Obras en la vía'},
      {'name': 'Jr. Las Flores', 'distance': '0.6 km', 'status': 'done', 'issue': null},
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: WorkerRouteAuditScreen(initialSegments: segments),
      ),
    );
    await tester.pump();

    expect(find.text('Cierre y Auditoría de Recorrido'), findsOneWidget);
    expect(find.text('Av. Principal'), findsOneWidget);
    expect(find.text('Calle Los Pinos'), findsOneWidget);
    expect(find.text('Jr. Las Flores'), findsOneWidget);
    expect(find.textContaining('Progreso General'), findsOneWidget);
  });
}
