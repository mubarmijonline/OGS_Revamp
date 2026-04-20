import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/firebase_constants.dart';

/// Firestore collection references and helper methods
class FirestoreCollections {
  FirestoreCollections._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Collection references
  static CollectionReference<Map<String, dynamic>> get users =>
      _db.collection(FirebaseConstants.usersCollection);

  static CollectionReference<Map<String, dynamic>> get notifications =>
      _db.collection(FirebaseConstants.notificationsCollection);

  static CollectionReference<Map<String, dynamic>> get ratings =>
      _db.collection(FirebaseConstants.ratingsCollection);

  static CollectionReference<Map<String, dynamic>> get studentActivity =>
      _db.collection(FirebaseConstants.studentActivityCollection);

  static CollectionReference<Map<String, dynamic>> get appVersion =>
      _db.collection(FirebaseConstants.appVersionCollection);

  static CollectionReference<Map<String, dynamic>> get pushNotifications =>
      _db.collection(FirebaseConstants.pushNotificationsCollection);

  // Subcollection reference
  static CollectionReference<Map<String, dynamic>> fcmTokens(String uid) =>
      users.doc(uid).collection(FirebaseConstants.fcmTokensSubcollection);

  /// Query notifications for a student, ordered by time desc, limited
  static Query<Map<String, dynamic>> notificationsForStudent(
    int studentId, {
    int limit = 30,
  }) {
    return notifications
        .where(FirebaseConstants.studentId, isEqualTo: studentId)
        .orderBy(FirebaseConstants.time, descending: true)
        .limit(limit);
  }

  /// Stream notifications for a student
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      notificationsStream(int studentId, {int limit = 30}) {
    return notificationsForStudent(studentId, limit: limit).snapshots();
  }

  /// Query ratings for a class + student
  static Query<Map<String, dynamic>> ratingsForClass(
    int classId, {
    int? studentId,
  }) {
    var query = ratings.where(FirebaseConstants.classId, isEqualTo: classId);
    if (studentId != null) {
      query = query.where(FirebaseConstants.studentId, isEqualTo: studentId);
    }
    return query;
  }

  /// Stream student activity for a class + student
  static Stream<QuerySnapshot<Map<String, dynamic>>> activityStream(
    int studentId, {
    int? classId,
  }) {
    var query = studentActivity.where(
      FirebaseConstants.studentId,
      isEqualTo: studentId,
    );
    if (classId != null) {
      query = query.where(FirebaseConstants.classId, isEqualTo: classId);
    }
    return query
        .orderBy(FirebaseConstants.date, descending: true)
        .limit(50)
        .snapshots();
  }

  /// Get app version
  static Future<String?> getAppVersion() async {
    final snapshot = await appVersion.limit(1).get();
    if (snapshot.docs.isNotEmpty) {
      return snapshot.docs.first.data()[FirebaseConstants.version] as String?;
    }
    return null;
  }

  /// Write a rating
  static Future<void> writeRating({
    required int classId,
    required int studentId,
    required double rating,
    required String review,
  }) async {
    final docRef = ratings.doc();
    await docRef.set({
      FirebaseConstants.classId: classId,
      FirebaseConstants.studentId: studentId,
      FirebaseConstants.rating: rating,
      FirebaseConstants.review: review,
      FirebaseConstants.ratingDate: FieldValue.serverTimestamp(),
      FirebaseConstants.id: docRef,
    });
  }

  /// Record a student activity.
  /// [uid] is auto-resolved from FirebaseAuth if not provided or empty,
  /// ensuring consistent tracking across devices for the same user.
  static Future<void> recordActivity({
    String? uid,
    required int studentId,
    required String studentName,
    required String studentMobile,
    required String activity,
    int? classId,
    String? subject,
    String? details,
  }) async {
    final resolvedUid = (uid != null && uid.isNotEmpty)
        ? uid
        : (FirebaseAuth.instance.currentUser?.uid ?? '');
    await studentActivity.add({
      FirebaseConstants.uid: resolvedUid,
      FirebaseConstants.studentId: studentId,
      FirebaseConstants.studentName: studentName,
      FirebaseConstants.studentMobile: studentMobile,
      FirebaseConstants.activity: activity,
      FirebaseConstants.date: FieldValue.serverTimestamp(),
      if (classId != null) FirebaseConstants.classId: classId,
      if (subject != null) FirebaseConstants.subject: subject,
      if (details != null) FirebaseConstants.details: details,
    });
  }

  /// Count unread notifications for a student (PRD: Firestore query)
  static Future<int> getUnreadNotificationCount({
    required int studentId,
  }) async {
    final snapshot = await notifications
        .where(FirebaseConstants.read, isEqualTo: false)
        .where(FirebaseConstants.studentId, isEqualTo: studentId)
        .get();
    return snapshot.docs.length;
  }

  /// Real-time stream of unread notification count for a student
  static Stream<int> unreadNotificationCountStream(int studentId) {
    return notifications
        .where(FirebaseConstants.read, isEqualTo: false)
        .where(FirebaseConstants.studentId, isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Batch update notifications as read
  static Future<void> markNotificationsAsRead(
      List<String> docIds) async {
    final batch = _db.batch();
    for (final docId in docIds) {
      batch.update(notifications.doc(docId), {FirebaseConstants.read: true});
    }
    await batch.commit();
  }

  /// Check if a user's Firestore record is invalid (all key fields empty/zero).
  /// PRD: queryUserRecordCount where email=='' AND display_name=='' AND
  /// student_id==0 AND phone_number=='' AND educational_system==''.
  /// Returns true if the user record is missing or has all-empty fields.
  static Future<bool> isUserRecordInvalid(String uid) async {
    try {
      final doc = await users.doc(uid).get();
      if (!doc.exists) return true;

      final data = doc.data();
      if (data == null) return true;

      final email = data[FirebaseConstants.email] as String? ?? '';
      final displayName = data[FirebaseConstants.displayName] as String? ?? '';
      final studentId = data[FirebaseConstants.studentId];
      final phoneNumber = data[FirebaseConstants.phoneNumber] as String? ?? '';
      final educationalSystem =
          data[FirebaseConstants.educationalSystem] as String? ?? '';

      return email.isEmpty &&
          displayName.isEmpty &&
          (studentId == null || studentId == 0) &&
          phoneNumber.isEmpty &&
          educationalSystem.isEmpty;
    } catch (e) {
      debugPrint('User validity check failed: $e');
      return false; // On error, don't force logout
    }
  }

  /// Count user docs with a specific email — used in registration flow
  /// to verify the Firebase user + Firestore doc were properly created.
  /// Returns the number of user docs with that email.
  static Future<int> queryUserRecordCountByEmail(String email) async {
    try {
      final snapshot = await users
          .where(FirebaseConstants.email, isEqualTo: email)
          .get();
      return snapshot.docs.length;
    } catch (e) {
      debugPrint('[Firestore] queryUserRecordCountByEmail error: $e');
      return 0;
    }
  }

  /// Write push notification for targeted delivery
  static Future<void> sendUserPushNotification({
    required String title,
    required String text,
    String? imageUrl,
    required List<DocumentReference> userRefs,
    required DocumentReference sender,
    String? initialPageName,
    Map<String, dynamic>? parameterData,
  }) async {
    await pushNotifications.add({
      FirebaseConstants.notificationTitle: title,
      FirebaseConstants.notificationText: text,
      if (imageUrl != null) FirebaseConstants.notificationImageUrl: imageUrl,
      FirebaseConstants.userRefs: userRefs,
      FirebaseConstants.sender: sender,
      FirebaseConstants.timestamp: FieldValue.serverTimestamp(),
      if (initialPageName != null)
        FirebaseConstants.initialPageName: initialPageName,
      if (parameterData != null)
        FirebaseConstants.parameterData: parameterData,
    });
  }
}
