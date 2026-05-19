import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  /// Broadcast stream of foreground messages so UI layers can show in-app
  /// notification banners while the app is active.
  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get onForegroundMessage =>
      _foregroundController.stream;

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
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint(
        '[FCM] permission status=${settings.authorizationStatus} '
        'alert=${settings.alert} badge=${settings.badge} sound=${settings.sound}');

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

    // iOS: wait for APNs registration before any getToken() call. Without
    // this, FirebaseMessaging.getToken() can return null (or a stale token)
    // on the first cold launch, leaving the device unreachable. We poll
    // briefly with a hard timeout so we never block app startup.
    if (Platform.isIOS) {
      final apns = await _waitForApnsToken();
      debugPrint('[FCM] APNs token: '
          '${apns == null ? 'NULL (push will NOT work — check APNs key in Firebase Console & notification permission)' : '${apns.substring(0, apns.length.clamp(0, 12))}…'}');
    }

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

  /// Poll for the iOS APNs device token for up to ~10 seconds. Returns the
  /// token when registered, or `null` when the OS never delivers one
  /// (typically: notification permission denied, no APNs entitlement, or no
  /// network connectivity to APNs).
  Future<String?> _waitForApnsToken() async {
    const maxAttempts = 20; // 20 × 500ms = 10s
    for (var i = 0; i < maxAttempts; i++) {
      try {
        final token = await _messaging.getAPNSToken();
        if (token != null && token.isNotEmpty) return token;
      } catch (e) {
        debugPrint('[FCM] getAPNSToken error: $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return null;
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

  /// Handle foreground message — display as local notification.
  ///
  /// On iOS, the system already presents the banner because we enabled
  /// `setForegroundNotificationPresentationOptions(alert: true,...)`. Calling
  /// `_localNotifications.show()` on top of that would produce two banners,
  /// so we skip the manual show on iOS.
  ///
  /// On Android, FCM only auto-displays the system tray notification when
  /// the app is in background/terminated state. In foreground we must show
  /// it ourselves.
  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[FCM] Foreground message: ${message.messageId}');

    // Broadcast for any in-app UI listeners (banner overlay, etc.)
    _foregroundController.add(message);

    if (Platform.isIOS) return; // iOS shows the system banner itself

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
      ),
      payload: message.data['initialPageName'],
    );
  }

  /// Get current FCM token
  Future<String?> getToken() async {
    if (Platform.isIOS) {
      // Make sure APNs registered first; otherwise getToken() can return null.
      await _waitForApnsToken();
    }
    final token = await _messaging.getToken();
    debugPrint('[FCM] getToken → ${token == null ? 'NULL' : '${token.substring(0, token.length.clamp(0, 16))}…'}');
    return token;
  }

  /// Listen to token refresh
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  StreamSubscription<String>? _refreshSub;
  String? _lastSyncedToken;
  // The uid this device's token is currently bound to. Tracked here so
  // logout/account-switch can reliably clean up the right Firestore doc
  // (even if the caller forgets to pass the previous uid).
  String? _boundUid;
  int? _boundStudentId;
  String? _boundMobile;

  /// Write the current device's FCM token to Firestore at
  /// `user/{uid}/fcm_tokens/{token}` so the backend
  /// `get_users_with_phone_numbers(student_id, mobile)` can resolve it.
  /// Also subscribes to token refresh and re-writes on rotation.
  ///
  /// Safe to call repeatedly. If called with a different `uid` than the
  /// previously-bound one (account switch), the old account's token doc is
  /// removed first so the previous user stops receiving pushes on this
  /// device.
  Future<void> syncFcmTokenToFirestore({
    required String uid,
    required int studentId,
    String? mobile,
  }) async {
    try {
      // Account switch on the same device: detach from old uid first.
      if (_boundUid != null && _boundUid != uid) {
        debugPrint('[FCM] Account switch detected: $_boundUid -> $uid; '
            'unbinding old uid before re-binding.');
        await unbindAccount(deleteDeviceToken: false);
      }

      // Get the device's FCM token. On iOS the APNs token must be ready
      // first or getToken() returns null. We retry a few times in case the
      // APNs/FCM SDK is still re-initializing after a logout.
      String? token;
      for (var attempt = 0; attempt < 5; attempt++) {
        if (Platform.isIOS) {
          await _waitForApnsToken();
        }
        try {
          token = await _messaging.getToken();
        } catch (e) {
          debugPrint('[FCM] getToken attempt ${attempt + 1} threw: $e');
        }
        if (token != null && token.isNotEmpty) break;
        debugPrint('[FCM] getToken returned null on attempt ${attempt + 1}; retrying...');
        await Future<void>.delayed(
            Duration(milliseconds: 500 * (attempt + 1)));
      }
      if (token == null || token.isEmpty) {
        debugPrint('[FCM] syncFcmTokenToFirestore: no token after retries '
            '(iOS: APNs not registered? Check notification permission & APNs key in Firebase Console.)');
        return;
      }
      await _writeTokenDoc(
        uid: uid,
        studentId: studentId,
        mobile: mobile,
        token: token,
      );
      _lastSyncedToken = token;
      _boundUid = uid;
      _boundStudentId = studentId;
      _boundMobile = mobile;
      debugPrint('[FCM] Token synced to Firestore for uid=$uid '
          '(token=${token.substring(0, token.length.clamp(0, 16))}…)');

      // Subscribe (re-subscribe) for refresh. Always targets the currently
      // bound uid via instance fields, never a captured local.
      await _refreshSub?.cancel();
      _refreshSub = _messaging.onTokenRefresh.listen((newToken) async {
        final currentUid = _boundUid;
        final currentStudentId = _boundStudentId;
        final currentMobile = _boundMobile;
        if (currentUid == null || currentStudentId == null) {
          debugPrint('[FCM] Token refreshed but no account bound; ignoring.');
          return;
        }
        try {
          await _writeTokenDoc(
            uid: currentUid,
            studentId: currentStudentId,
            mobile: currentMobile,
            token: newToken,
          );
          // Best-effort: remove the previous token doc so the backend
          // doesn't accumulate stale entries.
          if (_lastSyncedToken != null && _lastSyncedToken != newToken) {
            await FirebaseFirestore.instance
                .collection(FirebaseConstants.usersCollection)
                .doc(currentUid)
                .collection('fcm_tokens')
                .doc(_lastSyncedToken)
                .delete();
          }
          _lastSyncedToken = newToken;
          debugPrint('[FCM] Token refreshed and re-synced for uid=$currentUid');
        } catch (e) {
          debugPrint('[FCM] Token refresh sync failed: $e');
        }
      });
    } catch (e) {
      debugPrint('[FCM] syncFcmTokenToFirestore error: $e');
    }
  }

  Future<void> _writeTokenDoc({
    required String uid,
    required int studentId,
    required String? mobile,
    required String token,
  }) async {
    final firestore = FirebaseFirestore.instance;
    final userRef = firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(uid);
    final tokensCol = userRef.collection('fcm_tokens');

    // 1) Purge any prior token docs under this uid so this device replaces
    //    every previously-registered device for this account. Per user
    //    request: "when login must make the user remove any token and add
    //    its token to this mobile number".
    try {
      final existing = await tokensCol.get();
      for (final doc in existing.docs) {
        if (doc.id != token) {
          await doc.reference.delete();
        }
      }
      if (existing.docs.isNotEmpty) {
        debugPrint('[FCM] Purged ${existing.docs.length} prior token doc(s) for uid=$uid');
      }
    } catch (e) {
      debugPrint('[FCM] Purge prior tokens failed (non-fatal): $e');
    }

    // 2) Write the new token to the subcollection.
    await tokensCol.doc(token).set({
      'fcm_token': token,
      'device_type': Platform.isIOS ? 'iOS' : 'Android',
      'student_id': studentId,
      if (mobile != null && mobile.isNotEmpty) 'mobile': mobile,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // 3) Mirror onto the top-level user/{uid} doc under EVERY legacy field
    //    name the backend might read. The original FlutterFlow app stored
    //    the token as `FCMtoken` on the user doc; some Cloud Functions
    //    look at `fcm_token` / `fcmToken` / `fcm_identifier`. Writing all
    //    of them is harmless and guarantees the backend resolver finds the
    //    token regardless of which field name it expects.
    try {
      await userRef.set({
        'FCMtoken': token,
        'fcm_token': token,
        'fcmToken': token,
        'fcm_identifier': token,
        'fcmIdentifier': token,
        'device_type': Platform.isIOS ? 'iOS' : 'Android',
        'fcm_updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('[FCM] Mirrored token to user/$uid top-level legacy fields.');
    } catch (e) {
      debugPrint('[FCM] Mirror to user doc failed (non-fatal): $e');
    }
  }

  /// Unbind this device from the currently-bound account. Call this BEFORE
  /// `FirebaseAuth.signOut()` on logout.
  ///
  /// Steps:
  ///   1. Delete the token doc under the bound uid so the backend stops
  ///      sending pushes to this device for that account.
  ///   2. Cancel the onTokenRefresh subscription.
  ///   3. (Opt-in only) Call `FirebaseMessaging.deleteToken()` to invalidate
  ///      the device's FCM token entirely. This is **off by default** because
  ///      on iOS, deleting the token causes the very next `getToken()` call
  ///      (after re-login with a different account) to return null until
  ///      APNs re-registers, which leaves the new account unreachable. The
  ///      same device token is safe to re-bind to a new uid — only the
  ///      Firestore mapping needs to change.
  Future<void> unbindAccount({bool deleteDeviceToken = false}) async {
    final uid = _boundUid;
    try {
      await _refreshSub?.cancel();
      _refreshSub = null;

      if (uid != null) {
        final firestore = FirebaseFirestore.instance;
        final userRef =
            firestore.collection(FirebaseConstants.usersCollection).doc(uid);

        // Delete ALL token docs under this uid (not just the bound one) so
        // no stale entries survive the logout.
        try {
          final existing = await userRef.collection('fcm_tokens').get();
          for (final doc in existing.docs) {
            await doc.reference.delete();
          }
          debugPrint('[FCM] Removed ${existing.docs.length} token doc(s) for uid=$uid');
        } catch (e) {
          debugPrint('[FCM] Clear subcollection failed: $e');
        }

        // Clear the legacy mirrored fields on the user doc so the backend
        // resolver returns no token for this account on this device.
        try {
          await userRef.set({
            'FCMtoken': FieldValue.delete(),
            'fcm_token': FieldValue.delete(),
            'fcmToken': FieldValue.delete(),
            'fcm_identifier': FieldValue.delete(),
            'fcmIdentifier': FieldValue.delete(),
          }, SetOptions(merge: true));
          debugPrint('[FCM] Cleared legacy token fields on user/$uid');
        } catch (e) {
          debugPrint('[FCM] Clear legacy fields failed: $e');
        }
      }

      if (deleteDeviceToken) {
        try {
          await _messaging.deleteToken();
          debugPrint('[FCM] Device FCM token invalidated.');
        } catch (e) {
          debugPrint('[FCM] deleteToken error: $e');
        }
      }
    } catch (e) {
      debugPrint('[FCM] unbindAccount error: $e');
    } finally {
      _lastSyncedToken = null;
      _boundUid = null;
      _boundStudentId = null;
      _boundMobile = null;
    }
  }

  /// Backwards-compatible alias. Prefer [unbindAccount].
  Future<void> removeFcmTokenFromFirestore({required String uid}) =>
      unbindAccount();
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
