import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';

/// Welcome/Splash screen — 2-sec branded animation, then route based on session
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();

    // Auto-navigate after splash duration
    Timer(AppConstants.splashDuration, _navigate);
  }

  void _navigate() {
    if (!mounted) return;
    try {
      final appState = ref.read(appStateProvider);
      debugPrint('[WelcomeScreen] logginFlag=${appState.logginFlag}, studentID=${appState.studentID}, name=${appState.studentName}, internal=${appState.internalSystemFlag}');
      if (appState.logginFlag) {
        if (appState.internalSystemFlag) {
          context.go(RouteNames.internalDashboard);
        } else {
          context.go(RouteNames.homePage);
        }
      } else {
        context.go(RouteNames.loginPage);
      }
    } catch (e) {
      // If provider fails, go to login
      debugPrint('Navigation error: $e');
      context.go(RouteNames.loginPage);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.splashGradient,
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // OGS Logo with glow effect
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.35),
                      blurRadius: 50,
                      spreadRadius: 15,
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.5),
                      width: 3,
                    ),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/ogshub.jpg',
                      width: 134,
                      height: 134,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              )
                  .animate(controller: _controller)
                  .scale(
                    begin: const Offset(0.4, 0.4),
                    end: const Offset(1.0, 1.0),
                    duration: 700.ms,
                    curve: Curves.elasticOut,
                  )
                  .fadeIn(duration: 400.ms),

              const SizedBox(height: 28),

              // App name
              Text(
                'OGS Center',
                style: AppTextStyles.displayLarge.copyWith(
                  color: AppColors.textOnPrimary,
                  fontSize: 34,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w800,
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 400.ms, duration: 600.ms),

              const SizedBox(height: 6),

              // Tagline
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppColors.accent.withValues(alpha: 0.4), width: 1),
                  ),
                ),
                child: Text(
                  'Educational Excellence',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.accent.withValues(alpha: 0.9),
                    letterSpacing: 3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
                  .animate(controller: _controller)
                  .fadeIn(delay: 700.ms, duration: 600.ms),

              const SizedBox(height: 60),

              // Loading indicator
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.accent.withValues(alpha: 0.7),
                  ),
                ),
              ).animate(controller: _controller).fadeIn(delay: 1000.ms),
            ],
          ),
        ),
      ),
    );
  }
}
