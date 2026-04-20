import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/connectivity_service.dart';

/// Inline connectivity warning banner — auto-shows/hides based on real connectivity.
///
/// The ConnectivityService delays stream subscription by 30 seconds to avoid
/// cold-start false positives. This banner adds a 5-second debounce as
/// extra protection: disconnection must persist 5 seconds before showing.
class NoInternetBanner extends StatefulWidget {
  const NoInternetBanner({super.key});

  @override
  State<NoInternetBanner> createState() => _NoInternetBannerState();
}

class _NoInternetBannerState extends State<NoInternetBanner> {
  bool _showBanner = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    ConnectivityService.instance.isConnected.addListener(_onConnectivityChange);
  }

  void _onConnectivityChange() {
    final service = ConnectivityService.instance;
    final connected = service.isConnected.value;
    _debounceTimer?.cancel();

    if (!connected) {
      // Only show banner if we previously confirmed connectivity.
      if (!service.hasEverConnected.value) return;

      // Wait 5 seconds of sustained disconnection before showing
      _debounceTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && !service.isConnected.value && service.hasEverConnected.value) {
          setState(() => _showBanner = true);
        }
      });
    } else {
      // Hide immediately when reconnected
      if (_showBanner && mounted) {
        setState(() => _showBanner = false);
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    ConnectivityService.instance.isConnected.removeListener(_onConnectivityChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _showBanner ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 300),
      child: _showBanner
            ? Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  color: AppColors.error,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'No Internet Connection',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),

    );
  }
}
