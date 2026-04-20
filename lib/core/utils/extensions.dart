import 'package:intl/intl.dart';

/// String extensions
extension StringExtensions on String {
  /// Capitalize first letter
  String get capitalized =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';

  /// Is valid email
  bool get isValidEmail => RegExp(
        r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
      ).hasMatch(this);

  /// Is valid phone number (Egyptian format)
  bool get isValidPhone => RegExp(r'^01[0125][0-9]{8}$').hasMatch(this);

  /// Normalize Egyptian mobile to canonical 10-digit format (NO leading zero,
  /// matches what the backend DB stores, e.g. `1024527770`).
  /// Handles inputs like:
  ///   01024527770       → 1024527770
  ///   001024527770      → 1024527770
  ///   1024527770        → 1024527770
  ///   +201024527770     → 1024527770
  ///   201024527770      → 1024527770
  ///   00201024527770    → 1024527770
  String get normalizedMobile {
    // Keep digits only (drop +, spaces, dashes, etc.)
    var digits = replaceAll(RegExp(r'[^0-9]'), '');
    // Strip Egyptian country code (with or without leading zeros)
    digits = digits.replaceFirst(RegExp(r'^0*20'), '');
    // Strip ALL leading zeros — backend stores without leading zero
    digits = digits.replaceFirst(RegExp(r'^0+'), '');
    return digits;
  }

  /// Generate email from mobile for Firebase auth
  String get toFirebaseEmail => '$this@ogscenter.com';
}

/// DateTime extensions
extension DateTimeExtensions on DateTime {
  /// Format as dd/MM/yyyy
  String get formattedDate => DateFormat('dd/MM/yyyy').format(this);

  /// Format as dd/MM/yyyy HH:mm
  String get formattedDateTime => DateFormat('dd/MM/yyyy HH:mm').format(this);

  /// Format as HH:mm
  String get formattedTime => DateFormat('HH:mm').format(this);

  /// Relative time (e.g., "2 hours ago")
  String get timeAgo {
    final now = DateTime.now();
    final diff = now.difference(this);

    if (diff.inDays > 7) return formattedDate;
    if (diff.inDays > 1) return '${diff.inDays} days ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inHours > 1) return '${diff.inHours} hours ago';
    if (diff.inHours == 1) return '1 hour ago';
    if (diff.inMinutes > 1) return '${diff.inMinutes} minutes ago';
    return 'Just now';
  }

  /// Is today
  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  /// Is yesterday
  bool get isYesterday {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return year == yesterday.year &&
        month == yesterday.month &&
        day == yesterday.day;
  }

  /// Group label (Today / Yesterday / Earlier)
  String get groupLabel {
    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';
    return 'Earlier';
  }
}

/// Num extensions
extension NumExtensions on num {
  /// Format as currency with EGP
  String get asEGP => 'EGP ${toStringAsFixed(0)}';

  /// Format as currency with EGP and decimals
  String get asEGPDecimal => 'EGP ${toStringAsFixed(2)}';
}

/// Map extensions
extension MapExtensions on Map<String, dynamic> {
  /// Safe get with default
  T safeGet<T>(String key, T defaultValue) {
    final value = this[key];
    if (value == null) return defaultValue;
    if (value is T) return value;
    return defaultValue;
  }

  /// Safe get int
  int safeGetInt(String key, [int defaultValue = 0]) {
    final value = this[key];
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  /// Safe get double
  double safeGetDouble(String key, [double defaultValue = 0.0]) {
    final value = this[key];
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  /// Safe get string
  String safeGetString(String key, [String defaultValue = '']) {
    final value = this[key];
    if (value == null) return defaultValue;
    return value.toString();
  }
}
