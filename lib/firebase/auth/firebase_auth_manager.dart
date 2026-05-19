import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/firebase_constants.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../messaging/push_notification_service.dart';

/// Firebase Authentication manager — handles all auth operations
class FirebaseAuthManager {
  FirebaseAuthManager._();

  static FirebaseAuthManager? _instance;
  static FirebaseAuthManager get instance =>
      _instance ??= FirebaseAuthManager._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Current user
  User? get currentUser => _auth.currentUser;

  /// Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sign in with email and password (mobile@ogscenter.com format).
  ///
  /// Self-healing: if Firebase Auth and the OGS backend get out of sync
  /// (user changed their password in OGS but Firebase still has the old
  /// one), we ask the backend to overwrite the Firebase password via
  /// Admin SDK and then retry. This guarantees the FCM token sync
  /// (which depends on a successful Firebase Auth session) always runs.
  Future<UserCredential> signInWithEmailAndPassword({
    required String mobile,
    required String password,
  }) async {
    final email = '$mobile@ogscenter.com';

    Future<UserCredential> attemptSignIn() =>
        _auth.signInWithEmailAndPassword(email: email, password: password);

    try {
      return await attemptSignIn();
    } on FirebaseAuthException catch (e) {
      // Case 1: account doesn't exist yet → create it.
      if (e.code == 'user-not-found') {
        try {
          return await createUserWithEmailAndPassword(
            mobile: mobile,
            password: password,
          );
        } on FirebaseAuthException catch (createError) {
          if (createError.code == 'email-already-in-use') {
            // Race: user exists but with a different password.
            // Fall through to the silent-sync path below.
            final synced = await _syncFirebasePasswordOnBackend(
              mobile: mobile,
              password: password,
            );
            if (synced) return await attemptSignIn();
          }
          rethrow;
        }
      }

      // Case 2: wrong / invalid password — most likely backend reset
      // password but Firebase still has the old one. Ask backend to
      // overwrite Firebase password via Admin SDK, then retry once.
      if (e.code == 'wrong-password' ||
          e.code == 'invalid-credential' ||
          e.code == 'invalid-login-credentials') {
        final synced = await _syncFirebasePasswordOnBackend(
          mobile: mobile,
          password: password,
        );
        if (synced) {
          try {
            return await attemptSignIn();
          } on FirebaseAuthException catch (retryError) {
            debugPrint(
              '[Auth] Sign-in retry after password sync still failed: '
              '${retryError.code}',
            );
            rethrow;
          }
        }
      }

      rethrow;
    }
  }

  /// Calls the OGS backend (Admin SDK) to overwrite the Firebase Auth
  /// user's password with the supplied one. Returns true if the server
  /// reports success. Best-effort: any network/parse error returns false
  /// so the caller can rethrow the original FirebaseAuthException.
  Future<bool> _syncFirebasePasswordOnBackend({
    required String mobile,
    required String password,
  }) async {
    try {
      final res = await DioClient.instance.dio.post(
        ApiConstants.syncFirebasePassword,
        data: {
          'mobile': mobile,
          'password': password,
        },
      );
      final data = res.data;
      final ok = res.statusCode == 200 &&
          data is Map &&
          (data['state']?.toString().toLowerCase() == 'success' ||
              data['success'] == true);
      debugPrint(
        '[Auth] sync_firebase_password ok=$ok status=${res.statusCode} '
        'body=$data',
      );
      return ok;
    } catch (e) {
      debugPrint('[Auth] sync_firebase_password failed: $e');
      return false;
    }
  }

  /// Establish a Firebase Auth session using a server-minted custom token.
  ///
  /// Used by auto-login: when the app restarts and the OGS session is still
  /// valid (logginFlag=true) but `FirebaseAuth.currentUser` is null, we ask
  /// the backend — which already trusts the OGS session cookie — for a
  /// custom token tied to the user's Firebase uid. No password required,
  /// so this also self-heals accounts whose Firebase password is stale.
  ///
  /// Returns the signed-in [User] on success, or null on any failure
  /// (network, server error, malformed response). Safe to call repeatedly.
  Future<User?> signInWithCustomTokenFromBackend({
    required String mobile,
  }) async {
    try {
      final res = await DioClient.instance.dio.post(
        ApiConstants.firebaseCustomToken,
        data: {'mobile': mobile},
      );
      final data = res.data;
      if (res.statusCode != 200 || data is! Map) {
        debugPrint(
          '[Auth] firebase_custom_token bad response status=${res.statusCode} '
          'body=$data',
        );
        return null;
      }
      final token = data['custom_token']?.toString() ??
          data['token']?.toString() ??
          '';
      if (token.isEmpty) {
        debugPrint('[Auth] firebase_custom_token missing token field: $data');
        return null;
      }
      final cred = await _auth.signInWithCustomToken(token);
      debugPrint(
        '[Auth] signed in via custom token uid=${cred.user?.uid}',
      );
      return cred.user;
    } catch (e) {
      debugPrint('[Auth] signInWithCustomTokenFromBackend failed: $e');
      return null;
    }
  }

  /// Create user with email and password
  Future<UserCredential> createUserWithEmailAndPassword({
    required String mobile,
    required String password,
  }) async {
    final email = '$mobile@ogscenter.com';
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential;
  }

  /// Create or update user document in Firestore
  Future<void> createOrUpdateUserDoc({
    required String uid,
    required String email,
    required String displayName,
    String? photoUrl,
    String? phoneNumber,
    String? educationalSystem,
    String? parentMobile,
    String? accountType,
    int? studentId,
  }) async {
    final docRef =
        _firestore.collection(FirebaseConstants.usersCollection).doc(uid);

    final docSnap = await docRef.get();

    final data = {
      FirebaseConstants.uid: uid,
      FirebaseConstants.email: email,
      FirebaseConstants.displayName: displayName,
      FirebaseConstants.phoneNumber: phoneNumber ?? '',
      FirebaseConstants.educationalSystem: educationalSystem ?? '',
      FirebaseConstants.parentMobile: parentMobile ?? '',
      FirebaseConstants.accountType: accountType ?? 'student',
      FirebaseConstants.studentId: studentId ?? 0,
    };

    if (photoUrl != null) data[FirebaseConstants.photoUrl] = photoUrl;

    if (!docSnap.exists) {
      data[FirebaseConstants.createdTime] = FieldValue.serverTimestamp();
      await docRef.set(data);
    } else {
      await docRef.update(data);
    }
  }

  /// Sign out. Detaches this device's FCM token from the current account
  /// BEFORE clearing the auth session so the user stops receiving pushes
  /// for this account on this device, and the next login can bind a fresh
  /// token to the new account.
  Future<void> signOut() async {
    try {
      await PushNotificationService.instance.unbindAccount();
    } catch (e) {
      debugPrint('[Auth] FCM unbind on signOut failed: $e');
    }
    await _auth.signOut();
  }

  /// Delete current user
  Future<void> deleteUser() async {
    final user = _auth.currentUser;
    if (user != null) {
      // Detach FCM token first so the deleted account stops receiving
      // pushes on this device.
      try {
        await PushNotificationService.instance.unbindAccount();
      } catch (e) {
        debugPrint('[Auth] FCM unbind on deleteUser failed: $e');
      }
      // Delete user doc from Firestore
      await _firestore
          .collection(FirebaseConstants.usersCollection)
          .doc(user.uid)
          .delete();
      // Delete Firebase auth user
      await user.delete();
    }
  }

  /// Get user document reference
  DocumentReference getUserRef(String uid) {
    return _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(uid);
  }
}
