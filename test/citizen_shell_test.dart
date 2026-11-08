import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/features/citizen/presentation/citizen_shell_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'dummy_citizen_token',
      'account_type': 'ciudadano',
      'active_mode': 'ciudadano',
      'user_data': '{"id":10,"nombre_completo":"María García","nombres":"María","apellidos":"García","direccion":"Jr. Las Flores 245","zona_id":1,"zona_nombre":"Zona Norte"}',
    });
    await SessionStorage.init();
  });

  testWidgets('CitizenShellScreen renders institutional header, notification bell and 4 tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: CitizenShellScreen(),
      ),
    );
    await tester.pump();

    // Verify header branding
    expect(find.text('EcoRutas'), findsOneWidget);
    expect(find.text('Portal Vecinal · María'), findsOneWidget);

    // Verify notification bell badge exists
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);

    // Verify 4 navigation tabs exist
    expect(find.text('En Vivo'), findsOneWidget);
    expect(find.text('Comunidad'), findsOneWidget);
    expect(find.text('Horarios'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);

    // Switch to Comunidad tab
    await tester.tap(find.text('Comunidad'));
    await tester.pumpAndSettle();

    expect(find.text('Comunidad de Vecinos'), findsOneWidget);
    expect(find.text('Aportar'), findsOneWidget);
  });
}
