import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/firebase_constants.dart';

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

  /// Sign in with email and password (mobile@ogscenter.com format)
  Future<UserCredential> signInWithEmailAndPassword({
    required String mobile,
    required String password,
  }) async {
    final email = '$mobile@ogscenter.com';

    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
        // Create user if not found or credential invalid (new SDK behavior)
        try {
          return await createUserWithEmailAndPassword(
            mobile: mobile,
            password: password,
          );
        } on FirebaseAuthException catch (createError) {
          if (createError.code == 'email-already-in-use') {
            // User exists in Firebase with old password (e.g. after OGS
            // backend password reset). Cannot update Firebase password
            // from client without being signed in. Login proceeds without
            // Firebase auth — OGS backend is the source of truth.
            debugPrint(
              'Firebase: user $email exists with stale password. '
              'Login continues without Firebase auth.',
            );
          }
          rethrow;
        }
      }
      rethrow;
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

  /// Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Delete current user
  Future<void> deleteUser() async {
    final user = _auth.currentUser;
    if (user != null) {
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
