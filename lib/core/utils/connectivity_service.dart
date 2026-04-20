import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

/// Connectivity service wrapper — uses custom check addresses
/// to avoid false negatives on iOS simulator and restricted networks.
///
/// Starts optimistic (assumes connected). Only reports disconnection
/// after a warm-up period to avoid cold-start false positives.
class ConnectivityService {
  ConnectivityService._();

  static ConnectivityService? _instance;
  static ConnectivityService get instance =>
      _instance ??= ConnectivityService._();

  late final InternetConnection _checker;
  StreamSubscription<InternetStatus>? _subscription;

  /// Always starts true – we assume connected until proven otherwise.
  final ValueNotifier<bool> isConnected = ValueNotifier<bool>(true);

  /// Whether we have ever confirmed connectivity at least once.
  /// The banner should never show before this becomes true.
  final ValueNotifier<bool> hasEverConnected = ValueNotifier<bool>(false);

  /// Initialize and start listening to connectivity changes
  void initialize() {
    _checker = InternetConnection.createInstance(
      checkInterval: const Duration(seconds: 10),
      customCheckOptions: [
        InternetCheckOption(
          uri: Uri.parse('https://one.one.one.one'),
          timeout: const Duration(seconds: 5),
        ),
        InternetCheckOption(
          uri: Uri.parse('https://jsonplaceholder.typicode.com/posts/1'),
          timeout: const Duration(seconds: 5),
        ),
        InternetCheckOption(
          uri: Uri.parse('https://ogs.mubarmijonline.com'),
          timeout: const Duration(seconds: 5),
        ),
      ],
    );

    // Do a manual check to confirm connectivity. If connected,
    // mark hasEverConnected. If it returns false (cold-start DNS
    // issue), we simply ignore it and stay optimistic.
    _checker.hasInternetAccess.then((connected) {
      if (connected) {
        hasEverConnected.value = true;
      }
    });

    // DO NOT subscribe to the stream immediately.
    // The stream fires false disconnection events during cold start
    // (DNS resolution, iOS simulator, slow networks). We delay
    // subscription by 30 seconds to completely avoid this.
    Future.delayed(const Duration(seconds: 30), () {
      _subscription = _checker.onStatusChange.listen((status) {
        final connected = status == InternetStatus.connected;
        if (connected) {
          hasEverConnected.value = true;
          isConnected.value = true;
        } else {
          isConnected.value = false;
        }
      });
    });
  }

  /// Check if currently connected
  Future<bool> checkConnection() async {
    final connected = await _checker.hasInternetAccess;
    isConnected.value = connected;
    return connected;
  }

  /// Dispose the subscription
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}
