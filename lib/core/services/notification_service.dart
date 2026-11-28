import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../config/api_config.dart';
import '../network/api_client.dart';
import '../storage/session_storage.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String message;
  final DateTime timestamp;
  bool isRead;

  AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    this.isRead = false,
  });

  String get body => message;
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;
  static DateTime? _lastNotificationTime;

  // Lista dinámica reactiva de notificaciones
  static final List<AppNotificationItem> _notifications = [];
  static final ValueNotifier<List<AppNotificationItem>> notificationsNotifier =
      ValueNotifier<List<AppNotificationItem>>(List.unmodifiable(_notifications));
  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  static Future<void> init() async {
    if (_isInitialized) return;

    try {
      const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notificationsPlugin.initialize(initSettings);

      // Solicitar permiso explícito en Android 13+
      final androidImplementation =
          _notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidImplementation?.requestNotificationsPermission();

      _isInitialized = true;

      // Inicializar Firebase Cloud Messaging (FCM)
      try {
        await Firebase.initializeApp();
        final messaging = FirebaseMessaging.instance;
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );

        // Obtener y registrar el token FCM real en el backend
        final token = await messaging.getToken();
        if (token != null && token.isNotEmpty) {
          debugPrint('[FCM] Token obtenido: $token');
          await registerFcmToken(token: token);
        }

        // Escuchar renovaciones de token
        messaging.onTokenRefresh.listen((newToken) {
          registerFcmToken(token: newToken);
        });

        // Escuchar notificaciones push recibidas con la app abierta (Foreground)
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final notification = message.notification;
          if (notification != null) {
            showProximityAlert(
              title: notification.title ?? 'EcoRutas',
              body: notification.body ?? '',
              force: true,
            );
          }
        });
      } catch (fcmError) {
        debugPrint('[FCM] Firebase no disponible en este entorno: $fcmError');
      }
    } catch (e) {
      debugPrint('Error inicializando NotificationService: $e');
    }
  }

  /// Registra el token FCM del dispositivo en el backend para alertas push de proximidad
  static Future<void> registerFcmToken({String? token, int? zonaId}) async {
    try {
      final user = SessionStorage.user;
      final userId = user?['id']?.toString() ?? 'anon';
      final effectiveToken = token ?? 'fcm_token_${userId}_${DateTime.now().millisecondsSinceEpoch}';

      await ApiClient.post(
        ApiConfig.fcmRegisterToken,
        body: {
          'token': effectiveToken,
          'zona_id': zonaId ?? user?['zona_id'],
          'user_type': SessionStorage.isWorker ? 'personal' : 'ciudadano',
          'device_platform': defaultTargetPlatform.name,
        },
      );
    } catch (_) {
      // Ignorar fallo de red silenciosamente
    }
  }

  /// Emite una notificación del sistema con sonido y vibración y la añade al historial de la app.
  static Future<void> showProximityAlert({
    required String title,
    required String body,
    bool force = false,
  }) async {
    if (!_isInitialized) {
      await init();
    }

    final now = DateTime.now();
    if (!force && _lastNotificationTime != null && now.difference(_lastNotificationTime!).inMinutes < 3) {
      return;
    }
    _lastNotificationTime = now;

    // Agregar al historial real de la aplicación
    final newItem = AppNotificationItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: body,
      timestamp: now,
      isRead: false,
    );
    _notifications.insert(0, newItem);
    notificationsNotifier.value = List.unmodifiable(_notifications);
    _updateUnreadCount();

    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'ecorutas_proximity_channel',
        'Alertas de Recojo EcoRutas',
        channelDescription: 'Avisos en tiempo real sobre la proximidad del camión recolector',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
      );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.show(
        1001,
        title,
        body,
        platformDetails,
      );
    } catch (e) {
      debugPrint('Error enviando notificación: $e');
    }
  }

  static void markAllAsRead() {
    for (final n in _notifications) {
      n.isRead = true;
    }
    notificationsNotifier.value = List.unmodifiable(_notifications);
    unreadCountNotifier.value = 0;
  }

  static void markAsRead(String id) {
    for (final n in _notifications) {
      if (n.id == id) {
        n.isRead = true;
        break;
      }
    }
    notificationsNotifier.value = List.unmodifiable(_notifications);
    _updateUnreadCount();
  }

  static void _updateUnreadCount() {
    unreadCountNotifier.value = _notifications.where((n) => !n.isRead).length;
  }
}
