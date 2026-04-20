import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/extensions.dart';

/// Global app state — replaces FFAppState with same SharedPreferences keys
/// for seamless migration from the original FlutterFlow build.
class AppState {
  final int studentID;
  final String studentName;
  final String studentMobile;
  final bool logginFlag;
  final int walletBalance;
  final String parentmobile;
  final String email;
  final String educationalsystem;
  final String firstletter;
  final String lastletter;
  final String prParentMobile;
  final bool studentParentFlag;
  final String fcmToken;
  final int notificationcount;
  final String localAppVersion;

  // Internal system user
  final bool internalSystemFlag;
  final String internalUsername;
  final int internalCode;
  final int internalAdminFlag;
  final String internalCenterName;
  final List<String> internalRoles;
  final String internalFcmToken;

  // Ephemeral (not persisted)
  final bool waCodeFlag;
  final String fireBaseAppVersion;

  const AppState({
    this.studentID = 0,
    this.studentName = '',
    this.studentMobile = '',
    this.logginFlag = false,
    this.walletBalance = 0,
    this.parentmobile = '',
    this.email = '',
    this.educationalsystem = '',
    this.firstletter = '',
    this.lastletter = '',
    this.prParentMobile = '',
    this.studentParentFlag = false,
    this.fcmToken = '',
    this.notificationcount = 0,
    this.localAppVersion = '1.1.5',
    this.internalSystemFlag = false,
    this.internalUsername = '',
    this.internalCode = 0,
    this.internalAdminFlag = 0,
    this.internalCenterName = '',
    this.internalRoles = const [],
    this.internalFcmToken = '',
    this.waCodeFlag = false,
    this.fireBaseAppVersion = '',
  });

  AppState copyWith({
    int? studentID,
    String? studentName,
    String? studentMobile,
    bool? logginFlag,
    int? walletBalance,
    String? parentmobile,
    String? email,
    String? educationalsystem,
    String? firstletter,
    String? lastletter,
    String? prParentMobile,
    bool? studentParentFlag,
    String? fcmToken,
    int? notificationcount,
    String? localAppVersion,
    bool? internalSystemFlag,
    String? internalUsername,
    int? internalCode,
    int? internalAdminFlag,
    String? internalCenterName,
    List<String>? internalRoles,
    String? internalFcmToken,
    bool? waCodeFlag,
    String? fireBaseAppVersion,
  }) {
    return AppState(
      studentID: studentID ?? this.studentID,
      studentName: studentName ?? this.studentName,
      studentMobile: studentMobile ?? this.studentMobile,
      logginFlag: logginFlag ?? this.logginFlag,
      walletBalance: walletBalance ?? this.walletBalance,
      parentmobile: parentmobile ?? this.parentmobile,
      email: email ?? this.email,
      educationalsystem: educationalsystem ?? this.educationalsystem,
      firstletter: firstletter ?? this.firstletter,
      lastletter: lastletter ?? this.lastletter,
      prParentMobile: prParentMobile ?? this.prParentMobile,
      studentParentFlag: studentParentFlag ?? this.studentParentFlag,
      fcmToken: fcmToken ?? this.fcmToken,
      notificationcount: notificationcount ?? this.notificationcount,
      localAppVersion: localAppVersion ?? this.localAppVersion,
      internalSystemFlag: internalSystemFlag ?? this.internalSystemFlag,
      internalUsername: internalUsername ?? this.internalUsername,
      internalCode: internalCode ?? this.internalCode,
      internalAdminFlag: internalAdminFlag ?? this.internalAdminFlag,
      internalCenterName: internalCenterName ?? this.internalCenterName,
      internalRoles: internalRoles ?? this.internalRoles,
      internalFcmToken: internalFcmToken ?? this.internalFcmToken,
      waCodeFlag: waCodeFlag ?? this.waCodeFlag,
      fireBaseAppVersion: fireBaseAppVersion ?? this.fireBaseAppVersion,
    );
  }
}

/// SharedPreferences keys — MUST match original FlutterFlow keys exactly
class _Keys {
  static const studentID = 'studentID';
  static const studentName = 'studentName';
  static const studentMobile = 'studentMobile';
  static const logginFlag = 'logginFlag';
  static const walletBalance = 'walletBalance';
  static const parentmobile = 'parentmobile';
  static const email = 'email';
  static const educationalsystem = 'educationalsystem';
  static const firstletter = 'firstletter';
  static const lastletter = 'lastletter';
  static const prParentMobile = 'prParentMobile';
  static const studentParentFlag = 'studentParentFlag';
  static const fcmToken = 'FCMtoken';
  static const notificationcount = 'notificationcount';
  static const localAppVersion = 'LocalAppVersion';
  static const internalSystemFlag = 'internalSystemFlag';
  static const internalUsername = 'internalUsername';
  static const internalCode = 'internalCode';
  static const internalAdminFlag = 'internalAdminFlag';
  static const internalCenterName = 'internalCenterName';
  static const internalRoles = 'internalRoles';
  static const internalFcmToken = 'internalFcmToken';
}

/// Riverpod state notifier for global app state
class AppStateNotifier extends StateNotifier<AppState> {
  final SharedPreferences _prefs;

  AppStateNotifier(this._prefs) : super(const AppState()) {
    _loadFromPrefs();
  }

  void _loadFromPrefs() {
    state = AppState(
      studentID: _prefs.getInt(_Keys.studentID) ?? 0,
      studentName: _prefs.getString(_Keys.studentName) ?? '',
      studentMobile: _prefs.getString(_Keys.studentMobile) ?? '',
      logginFlag: _prefs.getBool(_Keys.logginFlag) ?? false,
      walletBalance: _prefs.getInt(_Keys.walletBalance) ?? 0,
      parentmobile: _prefs.getString(_Keys.parentmobile) ?? '',
      email: _prefs.getString(_Keys.email) ?? '',
      educationalsystem: _prefs.getString(_Keys.educationalsystem) ?? '',
      firstletter: _prefs.getString(_Keys.firstletter) ?? '',
      lastletter: _prefs.getString(_Keys.lastletter) ?? '',
      prParentMobile: _prefs.getString(_Keys.prParentMobile) ?? '',
      studentParentFlag: _prefs.getBool(_Keys.studentParentFlag) ?? false,
      fcmToken: _prefs.getString(_Keys.fcmToken) ?? '',
      notificationcount: _prefs.getInt(_Keys.notificationcount) ?? 0,
      localAppVersion: _prefs.getString(_Keys.localAppVersion) ?? '1.1.5',
      internalSystemFlag: _prefs.getBool(_Keys.internalSystemFlag) ?? false,
      internalUsername: _prefs.getString(_Keys.internalUsername) ?? '',
      internalCode: _prefs.getInt(_Keys.internalCode) ?? 0,
      internalAdminFlag: _prefs.getInt(_Keys.internalAdminFlag) ?? 0,
      internalCenterName: _prefs.getString(_Keys.internalCenterName) ?? '',
      internalRoles: _prefs.getStringList(_Keys.internalRoles) ?? [],
      internalFcmToken: _prefs.getString(_Keys.internalFcmToken) ?? '',
    );
  }

  Future<void> _persist() async {
    await Future.wait([
      _prefs.setInt(_Keys.studentID, state.studentID),
      _prefs.setString(_Keys.studentName, state.studentName),
      _prefs.setString(_Keys.studentMobile, state.studentMobile),
      _prefs.setBool(_Keys.logginFlag, state.logginFlag),
      _prefs.setInt(_Keys.walletBalance, state.walletBalance),
      _prefs.setString(_Keys.parentmobile, state.parentmobile),
      _prefs.setString(_Keys.email, state.email),
      _prefs.setString(_Keys.educationalsystem, state.educationalsystem),
      _prefs.setString(_Keys.firstletter, state.firstletter),
      _prefs.setString(_Keys.lastletter, state.lastletter),
      _prefs.setString(_Keys.prParentMobile, state.prParentMobile),
      _prefs.setBool(_Keys.studentParentFlag, state.studentParentFlag),
      _prefs.setString(_Keys.fcmToken, state.fcmToken),
      _prefs.setInt(_Keys.notificationcount, state.notificationcount),
      _prefs.setString(_Keys.localAppVersion, state.localAppVersion),
      _prefs.setBool(_Keys.internalSystemFlag, state.internalSystemFlag),
      _prefs.setString(_Keys.internalUsername, state.internalUsername),
      _prefs.setInt(_Keys.internalCode, state.internalCode),
      _prefs.setInt(_Keys.internalAdminFlag, state.internalAdminFlag),
      _prefs.setString(_Keys.internalCenterName, state.internalCenterName),
      _prefs.setStringList(_Keys.internalRoles, state.internalRoles),
      _prefs.setString(_Keys.internalFcmToken, state.internalFcmToken),
    ]);
  }

  /// Update login state from API response
  Future<void> setLoginData({
    required int studentID,
    required String studentName,
    required String studentMobile,
    required int walletBalance,
    required String parentmobile,
    required String email,
    required String educationalsystem,
    required String firstletter,
    required String lastletter,
    required String prParentMobile,
    required bool studentParentFlag,
  }) async {
    state = state.copyWith(
      studentID: studentID,
      studentName: studentName,
      studentMobile: studentMobile.normalizedMobile,
      logginFlag: true,
      walletBalance: walletBalance,
      parentmobile: parentmobile.normalizedMobile,
      email: email,
      educationalsystem: educationalsystem,
      firstletter: firstletter,
      lastletter: lastletter,
      prParentMobile: prParentMobile.isEmpty ? '' : prParentMobile.normalizedMobile,
      studentParentFlag: studentParentFlag,
    );
    await _persist();
  }

  /// Update selected student (parent account switching)
  Future<void> setSelectedStudent({
    required int studentID,
    required String studentName,
    required String studentMobile,
    required int walletBalance,
    required String email,
    required String educationalsystem,
    required String firstletter,
    required String lastletter,
  }) async {
    state = state.copyWith(
      studentID: studentID,
      studentName: studentName,
      studentMobile: studentMobile.normalizedMobile,
      walletBalance: walletBalance,
      email: email,
      educationalsystem: educationalsystem,
      firstletter: firstletter,
      lastletter: lastletter,
    );
    await _persist();
  }

  /// Update wallet balance
  Future<void> setWalletBalance(int balance) async {
    state = state.copyWith(walletBalance: balance);
    await _persist();
  }

  /// Update FCM token
  Future<void> setFcmToken(String token) async {
    state = state.copyWith(fcmToken: token);
    await _persist();
  }

  /// Update notification count
  Future<void> setNotificationCount(int count) async {
    state = state.copyWith(notificationcount: count);
    await _persist();
  }

  /// Increment notification count
  Future<void> incrementNotificationCount() async {
    state = state.copyWith(notificationcount: state.notificationcount + 1);
    await _persist();
  }

  /// Reset notification count
  Future<void> resetNotificationCount() async {
    state = state.copyWith(notificationcount: 0);
    await _persist();
  }

  /// Set WA code flag (ephemeral)
  void setWaCodeFlag(bool flag) {
    state = state.copyWith(waCodeFlag: flag);
  }

  /// Set Firebase app version (ephemeral)
  void setFireBaseAppVersion(String version) {
    state = state.copyWith(fireBaseAppVersion: version);
  }

  /// Set logginFlag
  Future<void> setLogginFlag(bool flag) async {
    state = state.copyWith(logginFlag: flag);
    await _persist();
  }

  /// Set parent mobile
  Future<void> setParentMobile(String mobile) async {
    state = state.copyWith(parentmobile: mobile);
    await _persist();
  }

  /// Set student-parent flag
  Future<void> setStudentParentFlag(bool flag) async {
    state = state.copyWith(studentParentFlag: flag);
    await _persist();
  }

  /// Set internal system login
  Future<void> setInternalLogin({
    required String username,
    int code = 0,
    int adminFlag = 0,
    String centerName = '',
    List<String> roles = const [],
  }) async {
    state = state.copyWith(
      internalSystemFlag: true,
      internalUsername: username,
      internalCode: code,
      internalAdminFlag: adminFlag,
      internalCenterName: centerName,
      internalRoles: roles,
      logginFlag: true,
    );
    await _persist();
  }

  /// Set internal FCM token (isolated from student token)
  Future<void> setInternalFcmToken(String token) async {
    state = state.copyWith(internalFcmToken: token);
    await _persist();
  }

  /// Full reset on sign out
  Future<void> reset() async {
    state = const AppState();
    await _prefs.clear();
  }

  /// Check if user is logged in
  bool get isLoggedIn => state.logginFlag;

  /// Check if parent account
  bool get isParentAccount => state.studentParentFlag;

  /// Check if internal system user
  bool get isInternalUser => state.internalSystemFlag;
}

/// Provider for SharedPreferences
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Must be overridden in ProviderScope');
});

/// Provider for AppStateNotifier
final appStateProvider =
    StateNotifierProvider<AppStateNotifier, AppState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AppStateNotifier(prefs);
});

/// Incremented to signal the home screen should reload its data.
/// Used when navigating back from attendance success, wallet success, etc.
final homeReloadProvider = StateProvider<int>((ref) => 0);
