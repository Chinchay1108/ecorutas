import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/main.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStorage.init();
  });

  testWidgets('App renders login screen with Figma design when unauthenticated', (WidgetTester tester) async {
    await tester.pumpWidget(const EcoRutasApp());
    await tester.pumpAndSettle();

    // Validar cabecera oficial
    expect(find.text('EcoRutas'), findsOneWidget);
    expect(find.text('Servicio de Recojo de Residuos'), findsOneWidget);

    // Validar selector tipo píldora
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Crear cuenta'), findsOneWidget);

    // Validar tarjetas de selección de rol
    expect(find.text('Ciudadano'), findsOneWidget);
    expect(find.text('Trabajador'), findsOneWidget);

    // Validar botón de acción y etiquetas
    expect(find.text('CORREO ELECTRÓNICO O DNI'), findsOneWidget);
    expect(find.text('CONTRASEÑA'), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
  });
}
