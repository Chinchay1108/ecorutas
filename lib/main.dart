import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'core/constants/app_constants.dart';
import 'core/services/notification_service.dart';
import 'core/storage/session_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/truck_marker_helper.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/citizen/presentation/citizen_shell_screen.dart';
import 'features/worker/presentation/worker_shell_screen.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (_) {}
  await SessionStorage.init();
  await TruckMarkerHelper.preload();
  await NotificationService.init();

  runApp(const EcoRutasApp());
}

class EcoRutasApp extends StatelessWidget {
  const EcoRutasApp({super.key});

  @override
  Widget build(BuildContext context) {
    Widget initialScreen;

    if (SessionStorage.isLoggedIn) {
      if (SessionStorage.activeMode == 'trabajador') {
        initialScreen = const WorkerShellScreen();
      } else {
        initialScreen = const CitizenShellScreen();
      }
    } else {
      initialScreen = const LoginScreen();
    }

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: initialScreen,
    );
  }
}
