import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../core/constants/firebase_constants.dart';

/// Top-level background message handler — must be a top-level function
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FCM] Background message: ${message.messageId}');
  // No need to show local notification here — FCM automatically shows
  // the notification in the system tray when the app is in background/terminated
  // if the message contains a 'notification' payload.
}

/// Push notification service — handles FCM setup, local notifications, and message routing
class PushNotificationService {
  PushNotificationService._();

  static PushNotificationService? _instance;
  static PushNotificationService get instance =>
      _instance ??= PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// Callback for notification taps (background/terminated)
  ValueChanged<RemoteMessage>? onMessageOpenedApp;

  /// Android notification channel
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'ogs_center_notifications',
    'OGS Center Notifications',
    description: 'Notifications from OGS Center',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  /// Initialize and request permissions
  Future<void> initialize() async {
    // Request permissions (iOS + Android 13+)
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Register background handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Initialize local notifications for foreground display
    await _initLocalNotifications();

    // iOS: show notifications in foreground
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Setup foreground message handler — show local notification
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Background/terminated message tap handler
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('[FCM] Message opened app: ${message.messageId}');
      onMessageOpenedApp?.call(message);
    });

    // Check if app was opened from terminated state via notification
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('[FCM] Initial message: ${initialMessage.messageId}');
      // Delay routing to allow app to fully initialize
      Future.delayed(const Duration(seconds: 1), () {
        onMessageOpenedApp?.call(initialMessage);
      });
    }
  }

  /// Initialize flutter_local_notifications
  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        debugPrint('[LocalNotif] Notification tapped: ${details.payload}');
      },
    );

    // Create Android notification channel
    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);
    }
  }

  /// Handle foreground message — display as local notification
  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[FCM] Foreground message: ${message.messageId}');

    final notification = message.notification;
    if (notification == null) return;

    _localNotifications.show(
      notification.hashCode,
      notification.title ?? 'OGS Center',
      notification.body ?? '',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: message.data['initialPageName'],
    );
  }

  /// Get current FCM token
  Future<String?> getToken() async {
    return await _messaging.getToken();
  }

  /// Listen to token refresh
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;
}

/// FCM Token service — registers token with Cloud Function
class FcmTokenService {
  FcmTokenService._();

  static FcmTokenService? _instance;
  static FcmTokenService get instance => _instance ??= FcmTokenService._();

  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: FirebaseConstants.functionsRegion);

  /// Register FCM token via Cloud Function
  Future<void> addFcmToken(String token) async {
    try {
      final callable = _functions.httpsCallable('addFcmToken');
      await callable.call({
        'fcm_token': token,
        'device_type': Platform.isIOS ? 'iOS' : 'Android',
      });
      debugPrint('[FCM] Token registered successfully');
    } catch (e) {
      debugPrint('[FCM] Error registering token: $e');
    }
  }
}
