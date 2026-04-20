import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_button.dart';

/// Failed response screen — shows error from API $.reason, retry & back buttons.
class FailedResponseScreen extends StatelessWidget {
  final String reason;
  final VoidCallback? onRetry;

  const FailedResponseScreen({
    super.key,
    required this.reason,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 2),

              // Error icon
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.error.withValues(alpha: 0.1),
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 52,
                ),
              )
                  .animate()
                  .shake(
                    delay: 200.ms,
                    duration: 500.ms,
                    hz: 3,
                    offset: const Offset(4, 0),
                  )
                  .fadeIn(duration: 300.ms),

              const SizedBox(height: 28),

              // Title
              Text(
                'Something Went Wrong',
                style: AppTextStyles.headlineMedium.copyWith(
                  color: AppColors.error,
                ),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 300.ms),

              const SizedBox(height: 12),

              // Reason
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.error.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        reason,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 450.ms),

              const Spacer(flex: 3),

              // Retry
              if (onRetry != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: 'Try Again',
                    onPressed: onRetry!,
                  ),
                ).animate().fadeIn(delay: 600.ms),
                const SizedBox(height: 12),
              ],

              // Back to home — pop then go per PRD
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: 'Back to Home',
                  variant: AppButtonVariant.secondary,
                  onPressed: () {
                    if (context.canPop()) context.pop();
                    context.go(RouteNames.homePage);
                  },
                ),
              ).animate().fadeIn(delay: 700.ms),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
