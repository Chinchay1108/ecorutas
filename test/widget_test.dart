import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/main.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStorage.init();
  });

  testWidgets('App renders login screen when unauthenticated', (WidgetTester tester) async {
    await tester.pumpWidget(const EcoRutasApp());
    await tester.pumpAndSettle();

    expect(find.text('Iniciar Sesión'), findsOneWidget);
    expect(find.text('DNI o Correo electrónico'), findsOneWidget);
    expect(find.text('¿Eres vecino y no tienes cuenta? Regístrate como ciudadano'), findsOneWidget);
  });
}
