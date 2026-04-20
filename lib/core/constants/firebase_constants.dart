/// Firebase collection and field name constants
class FirebaseConstants {
  FirebaseConstants._();

  // Collection names
  static const String usersCollection = 'user';
  static const String notificationsCollection = 'notification';
  static const String ratingsCollection = 'rating';
  static const String studentActivityCollection = 'student_activity';
  static const String appVersionCollection = 'app_version';
  static const String pushNotificationsCollection =
      'ff_user_push_notifications';
  static const String fcmTokensSubcollection = 'fcm_tokens';

  // User fields
  static const String uid = 'uid';
  static const String email = 'email';
  static const String displayName = 'display_name';
  static const String photoUrl = 'photo_url';
  static const String phoneNumber = 'phone_number';
  static const String createdTime = 'created_time';
  static const String educationalSystem = 'educational_system';
  static const String parentMobile = 'parent_mobile';
  static const String accountType = 'account_type';
  static const String studentId = 'student_id';

  // Notification fields
  static const String title = 'title';
  static const String content = 'content';
  static const String image = 'image';
  static const String time = 'time';
  static const String classId = 'class_id';
  static const String subject = 'subject';
  static const String drName = 'dr_name';
  static const String source = 'source';
  static const String read = 'read';

  // Rating fields
  static const String ratingDate = 'rating_date';
  static const String review = 'review';
  static const String rating = 'rating';
  static const String id = 'id';

  // Student activity fields
  static const String studentName = 'student_name';
  static const String studentMobile = 'student_mobile';
  static const String activity = 'activity';
  static const String date = 'date';
  static const String details = 'details';

  // App version field
  static const String version = 'version';

  // Push notification fields
  static const String notificationTitle = 'notification_title';
  static const String notificationText = 'notification_text';
  static const String notificationImageUrl = 'notification_image_url';
  static const String userRefs = 'user_refs';
  static const String initialPageName = 'initial_page_name';
  static const String parameterData = 'parameter_data';
  static const String sender = 'sender';
  static const String timestamp = 'timestamp';

  // FCM token fields
  static const String fcmToken = 'fcm_token';
  static const String deviceType = 'device_type';
  static const String createdAt = 'created_at';

  // Firebase project config
  static const String projectId = 'ogshub-af6b5';
  static const String storageBucket = 'ogshub-af6b5.firebasestorage.app';
  static const String functionsRegion = 'us-central1';
}
