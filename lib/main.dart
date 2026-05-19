import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/network/dio_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/connectivity_service.dart';
import 'firebase_options.dart';
import 'firebase/messaging/push_notification_service.dart';
import 'shared/providers/app_state_provider.dart';
import 'shared/widgets/in_app_notification_banner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Status bar style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // Firebase init
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Register FCM background handler immediately after Firebase init
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }

  // Crashlytics — catch all Flutter errors
  if (!kDebugMode) {
    try {
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      debugPrint('Crashlytics setup failed: $e');
    }
  }

  // Performance monitoring
  try {
    await FirebasePerformance.instance
        .setPerformanceCollectionEnabled(!kDebugMode);
  } catch (e) {
    debugPrint('Firebase Performance setup failed: $e');
  }

  // Dio network layer
  DioClient.instance.initialize();

  // SharedPreferences
  final prefs = await SharedPreferences.getInstance();

  // Connectivity monitoring
  ConnectivityService.instance.initialize();

  // Push notifications
  try {
    await PushNotificationService.instance.initialize();
  } catch (e) {
    debugPrint('Push notification init failed: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWith((_) => prefs),
      ],
      child: const OgsApp(),
    ),
  );
}

class OgsApp extends ConsumerWidget {
  const OgsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'OGS Center',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      builder: (context, child) {
        // Global connectivity banner overlay
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.0)),
          child: InAppNotificationHost(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
