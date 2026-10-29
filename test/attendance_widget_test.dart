import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/features/worker/presentation/tabs/worker_attendance_tab.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStorage.init();
  });

  testWidgets('WorkerAttendanceTab build test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WorkerAttendanceTab(),
        ),
      ),
    );
    await tester.pump();
  });
}
