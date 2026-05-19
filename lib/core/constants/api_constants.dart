/// API endpoint constants
class ApiConstants {
  ApiConstants._();

  static const String baseUrl = 'https://ogs.mubarmijonline.com';

  // Auth endpoints
  static const String login = '/login_mobile?postman';
  static const String changePassword = '/change_password_mobile?postman';
  static const String logout = '/logout';
  static const String createParentAccount = '/create_parent_account?postman';
  static const String createStudent = '/create_student_mobile?postman';
  static const String confirmWaCode = '/confirm_wa_code?postman';
  static const String waCodeExpire = '/wa_code_expire?postman';
  static const String sendWaCode = '/send_wa_code?postman';
  static const String deleteStudentAccount =
      '/mobile_delete_student_account?postman';
  static const String forgotPassword = '/forgot_password_mobile?postman';

  /// Public mobile endpoint that returns the list of educational systems
  /// available for the student sign-up dropdown. No admin session required.
  /// Response: {state: success, data: [{edu_id, educational_system}, ...]}
  static const String getEducationalSystems =
      '/mobile_get_educational_systems?postman';

  /// Server-side endpoint that overwrites the Firebase Auth user's password
  /// to match the OGS backend password (Admin SDK). Used by the client when
  /// Firebase signIn fails because the two systems are out of sync (e.g.
  /// after a password reset that didn't propagate). Body: {mobile, password}.
  static const String syncFirebasePassword =
      '/sync_firebase_password?postman';

  /// Server-side endpoint that mints a Firebase Auth custom token for the
  /// caller, identified by the OGS session cookie (no password required).
  /// Used by the client at app start / auto-login when there is no live
  /// Firebase session, so the FCM token can still be written to Firestore.
  /// Body: {mobile}.  Returns: {state: success, custom_token: "..."}.
  static const String firebaseCustomToken =
      '/firebase_custom_token?postman';

  // Home endpoints
  static const String registeredClasses = '/mobile_registered_class?postman';
  static const String attendanceRegisteredClasses =
      '/mobile_registered_attendance_class?postman';
  static const String walletBalance = '/mobile_wallet_balance?postman';

  // Registration endpoints
  static const String openRegistration = '/mobile_open_registeration?postman';
  static const String requestStatus =
      '/mobile_registeration_request_status?postman';
  static const String requestRegistration =
      '/registeration_mobile_app?add_registeration&postman';
  static const String addRegistration =
      '/registeration_mobile_app?add_registeration&postman';
  static const String cancelRequest =
      '/cancel_registeration_request?add_registeration&postman';

  // Attendance endpoints
  static const String requestAttendance =
      '/mobile_attendance?add_attendance&postman';
  static const String attendanceRequestData =
      '/mobile_attendance_request_data?postman';
  static const String attendanceHistory = '/mobile_attendance_history?postman';

  // Wallet endpoints
  static const String requestWallet =
      '/mobile_wallet_request?add_wallet_request&postman';
  static const String walletRequestData =
      '/mobile_wallet_request_data?postman';
  static const String walletTransactions =
      '/mobile_wallet_transactions?postman';

  // Parent & misc endpoints
  static const String chooseStudents = '/choose_parent_students?postman';
  static const String recentAttendance =
      '/mobile_recent_attendent_class?postman';
  static const String getInstaPayAccounts =
      '/instapay_management?get_instapay_data&postman';

  // Class Group endpoints
  static const String classGroup = '/mobile_get_class_group?postman';
  static const String classGroupStudent =
      '/mobile_get_class_group_student?postman';

  // Student receipts
  static const String studentReceipts = '/mobile_student_receipts?postman';

  // Universal receipt
  static const String universalReceipt = '/mobile_universal_receipt?postman';

  // InstaPay image parsing (OCR)
  static const String parseInstapayImage = '/mobile_parse_image?postman';

  // Instructor endpoints
  static const String getInstructors = '/mobile_get_instructors?postman';
  static const String getInstructorClasses =
      '/mobile_get_instructor_classes?postman';
  static const String getInstructorsWithClasses =
      '/mobile_get_instructors_with_classes?postman';

  // Payment request endpoints
  static const String addPaymentRequest =
      '/mobile_payment_request?postman&add_payment_request';
  static const String paymentRequestData =
      '/mobile_payment_request_data?postman';

  // Internal system endpoints
  static const String loginInternal = '/login_internal_mobileapp?postman';
  static const String confirmAttendance =
      '/mobile_confirm_attendance?confirm_attendance_request&postman';
  static const String validateAttendance =
      '/mobile_validate_attendance?postman';
  static const String internalRegisterFcm =
      '/internal_register_fcm_token?postman';
  static const String internalUnregisterFcm =
      '/internal_unregister_fcm_token?postman';
  static const String internalPendingRequests =
      '/mobile_internal_pending_requests?postman';
  static const String internalApproveRequest =
      '/mobile_internal_approve_request?postman';
  static const String internalRejectRequest =
      '/mobile_internal_reject_request?postman';

  // Internal — Student Lookup (detailed classes)
  static const String internalStudentClasses =
      '/mobile_internal_student_classes?postman';

  // Internal — Classes Management
  static const String internalClassData = '/class_data?postman';
  static const String internalChangeDisplayName =
      '/change_display_name_class?postman';
  static const String internalChangeClassDetails =
      '/change_class_details?postman';
  static const String internalChangeMinFees =
      '/change_class_min_class_fees?postman';
  static const String internalChangeRegFlag =
      '/change_class_registeration_flag?postman';
  static const String internalChangeMobileFlag =
      '/change_class_mobile_app_flag?postman';

  // Internal — Registration Requests
  static const String internalRegRequestsData =
      '/request_registeration_mobileApp_data?postman';
  static const String internalApproveRegistration =
      '/approve_registeration_request?postman';

  // Internal — Attendance Requests
  static const String internalAttSubjects =
      '/mobile_internal_attendance_subjects?postman';
  static const String internalAttRequestsData =
      '/mobile_internal_attendance_requests?postman';
  static const String internalApproveAtt =
      '/request_attendance?add_attendance_request&postman';

  // Internal — Wallet Requests
  static const String internalWalletSubjects =
      '/mobile_internal_wallet_subjects?postman';
  static const String internalWalletRequestsData =
      '/mobile_internal_wallet_requests?postman';
  static const String internalApproveWallet =
      '/request_wallet?add_wallet_transactiont&postman';

  // Internal — Payment Requests
  static const String internalPaymentSubjects =
      '/payment_request_subject?postman';
  static const String internalPaymentRequestsData =
      '/request_payment_mobileApp_data?postman';
  static const String internalApprovePayment =
      '/request_payment?add_payment_transaction&postman';

  // Internal — Pending Counts
  static const String internalPendingCounts =
      '/mobile_internal_pending_counts?postman';

  // Admin notification
  static const String sendAdminNotification =
      '/mobile_internal_send_admin_notification';

  // Third-party
  static const String whatsAppApi =
      'https://waapi.app/api/v1/instances/28923/client/action/send-message';
  static const String fcmSendUrl =
      'https://fcm.googleapis.com/v1/projects/ogshub-af6b5/messages:send';
}
