import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_colors.dart';

/// Full-screen semi-transparent overlay during API calls
class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: AppColors.overlay.withValues(alpha: 0.5),
            child: Center(
              child: ClipOval(
                child: Image.asset(
                  'assets/images/ogshub.jpg',
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .fadeIn(
                    begin: 0.5,
                    duration: 800.ms,
                    curve: Curves.easeInOut,
                  ),
            ),
          ),
      ],
    );
  }
}
