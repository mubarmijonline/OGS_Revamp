import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Circle avatar with initials, navy bg, white text
class AvatarInitials extends StatelessWidget {
  final String firstLetter;
  final String lastLetter;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;

  const AvatarInitials({
    super.key,
    required this.firstLetter,
    required this.lastLetter,
    this.size = 48,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            backgroundColor ?? AppColors.primary,
            backgroundColor?.withValues(alpha: 0.8) ?? AppColors.primaryLight,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: (backgroundColor ?? AppColors.primary).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Text(
          '${firstLetter.toUpperCase()}${lastLetter.toUpperCase()}',
          style: AppTextStyles.titleLarge.copyWith(
            color: textColor ?? AppColors.textOnPrimary,
            fontSize: size * 0.38,
          ),
        ),
      ),
    );
  }
}
