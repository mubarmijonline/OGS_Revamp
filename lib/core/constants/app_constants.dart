/// Application-wide constants
class AppConstants {
  AppConstants._();

  static const String applicationCode = '51';
  static const String localAppVersion = '1.2.15';
  static const String appName = 'ogscenter';
  static const String appVersion = '1.2.15';
  static const int appBuildNumber = 22;

  /// Deep link scheme
  static const String deepLinkScheme = 'ogscenter';
  static const String deepLinkHost = 'ogscenter.com';

  /// Account types
  static const String accountTypeStudent = 'student';
  static const String accountTypeParent = 'parent';

  /// Activity types
  static const String activityLogin = 'LogIn';
  static const String activityLogout = 'LogOut';
  static const String activityRequestAttendance = 'Request Attendance';
  static const String activityRequestWallet = 'Add Wallet Transaction';
  static const String activityRegister = 'Request Registeration';
  static const String activityCancelRegistration = 'Cancel Registeration Request';
  static const String activityChangePassword = 'Change Password';
  static const String activityDeleteAccount = 'Delete Account';
  static const String activityCheckAttendance = 'Check Attendance Transaction';
  static const String activityPaymentRequest = 'Payment Request';
  static const String activitySubmitRating = 'Submit Rating';
  static const String activityViewClassDetails = 'View Class Details';
  static const String activityViewNotifications = 'View Notifications';

  /// Activity types shown in class Activity tab (transactions & requests only)
  static const List<String> classActivityTypes = [
    activityRequestAttendance,
    activityRequestWallet,
    activityRegister,
    activityCancelRegistration,
    activityCheckAttendance,
    activityPaymentRequest,
  ];

  /// Debounce duration
  static const Duration searchDebounceDuration = Duration(milliseconds: 400);

  /// Notification limit
  static const int notificationLimit = 30;

  /// Splash duration
  static const Duration splashDuration = Duration(seconds: 2);
}
