import 'package:flutter/material.dart';

/// App color palette — navy & gold educational brand
class AppColors {
  AppColors._();

  // Brand colors
  static const Color primary = Color(0xFF0B2A4D);
  static const Color primaryLight = Color(0xFF1A3F6F);
  static const Color primaryDark = Color(0xFF061B33);
  static const Color accent = Color(0xFFC9A84C);
  static const Color accentLight = Color(0xFFE0C875);
  static const Color accentDark = Color(0xFFA88A30);

  // Surface & background
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF4F6FA);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color scaffoldBackground = Color(0xFFF4F6FA);

  // Text
  static const Color textPrimary = Color(0xFF0D1B2A);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF9CA3AF);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnAccent = Color(0xFF0D1B2A);

  // Semantic
  static const Color error = Color(0xFFE53935);
  static const Color errorLight = Color(0xFFFFF0F0);
  static const Color success = Color(0xFF2E7D32);
  static const Color successLight = Color(0xFFE8F5E9);
  static const Color warning = Color(0xFFF57F17);
  static const Color warningLight = Color(0xFFFFF8E1);
  static const Color info = Color(0xFF1565C0);
  static const Color infoLight = Color(0xFFE3F2FD);

  // Status badges
  static const Color pendingBg = Color(0xFFFFF3E0);
  static const Color pendingText = Color(0xFFE65100);
  static const Color approvedBg = Color(0xFFE8F5E9);
  static const Color approvedText = Color(0xFF2E7D32);
  static const Color cancelledBg = Color(0xFFF3E5F5);
  static const Color cancelledText = Color(0xFF7B1FA2);
  static const Color rejectedBg = Color(0xFFFFEBEE);
  static const Color rejectedText = Color(0xFFC62828);

  // Other
  static const Color divider = Color(0xFFE5E7EB);
  static const Color shimmerBase = Color(0xFFE0E0E0);
  static const Color shimmerHighlight = Color(0xFFF5F5F5);
  static const Color shadow = Color(0x1A000000);
  static const Color overlay = Color(0x80000000);
  static const Color navBarBackground = Color(0xFF0B2A4D);
  static const Color unreadNotification = Color(0xFFFFF8E1);

  // Gradient
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryLight],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, accentLight],
  );

  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [primaryDark, primary, primaryLight],
  );
}
