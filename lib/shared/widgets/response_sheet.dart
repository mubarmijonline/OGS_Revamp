import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'app_button.dart';

/// Bottom sheet for API success/failure feedback
class ResponseSheet extends StatelessWidget {
  final bool isSuccess;
  final String title;
  final String message;
  final String? buttonLabel;
  final VoidCallback? onButtonPressed;

  const ResponseSheet({
    super.key,
    required this.isSuccess,
    required this.title,
    required this.message,
    this.buttonLabel,
    this.onButtonPressed,
  });

  /// Show as bottom sheet
  static Future<void> show({
    required BuildContext context,
    required bool isSuccess,
    required String title,
    required String message,
    String? buttonLabel,
    VoidCallback? onButtonPressed,
  }) {
    return showModalBottomSheet(
      context: context,
      isDismissible: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ResponseSheet(
        isSuccess: isSuccess,
        title: title,
        message: message,
        buttonLabel: buttonLabel,
        onButtonPressed: onButtonPressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),

          // Icon
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSuccess ? AppColors.successLight : AppColors.errorLight,
            ),
            child: Icon(
              isSuccess
                  ? Icons.check_circle_rounded
                  : Icons.error_rounded,
              size: 40,
              color: isSuccess ? AppColors.success : AppColors.error,
            ),
          ),
          const SizedBox(height: 20),

          // Title
          Text(
            title,
            style: AppTextStyles.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),

          // Message
          Text(
            message,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          // Button
          AppButton(
            label: buttonLabel ?? 'OK',
            onPressed: onButtonPressed ?? () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
