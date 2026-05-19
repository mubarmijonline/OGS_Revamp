import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/utils/extensions.dart';
import '../../../firebase/auth/firebase_auth_manager.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../firebase/messaging/push_notification_service.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../data/auth_repository.dart';
import '../../internal_system/data/internal_system_repository.dart';
import 'forgot_password_sheet.dart';

/// Login screen with Login + Register tabs
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;

  /// Safely parse a dynamic value to int (handles String, num, null)
  static int? _safeInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  // Login form
  final _loginFormKey = GlobalKey<FormState>();
  final _loginMobileCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();
  // Always student — parent login removed
  final String _loginAccountType = AppConstants.accountTypeStudent;

  // Register form
  final _registerFormKey = GlobalKey<FormState>();
  int _registerStep = 0;
  final _registerFirstNameCtrl = TextEditingController();
  final _registerLastNameCtrl = TextEditingController();
  final _registerMobileCtrl = TextEditingController();
  final _registerPasswordCtrl = TextEditingController();
  final _registerConfirmPasswordCtrl = TextEditingController();
  final _registerParentMobileCtrl = TextEditingController();
  final _registerEmailCtrl = TextEditingController();
  final _registerSchoolCtrl = TextEditingController();
  final _registerYearCtrl = TextEditingController();
  String _registerEducationalSystem = '';

  // Internal system login form
  final _internalFormKey = GlobalKey<FormState>();
  final _internalUsernameCtrl = TextEditingController();
  final _internalPasswordCtrl = TextEditingController();

  // Educational systems — fetched from /mobile_get_educational_systems on init.
  // Falls back to a hard-coded list if the request fails so the user can
  // still complete sign-up offline / on backend outage.
  static const List<EducationalSystem> _fallbackEducationalSystems = [
    EducationalSystem(eduId: 0, name: 'National'),
    EducationalSystem(eduId: 0, name: 'IGCSE'),
    EducationalSystem(eduId: 0, name: 'American Diploma'),
    EducationalSystem(eduId: 0, name: 'IB'),
    EducationalSystem(eduId: 0, name: 'French'),
    EducationalSystem(eduId: 0, name: 'German'),
    EducationalSystem(eduId: 0, name: 'Azhar'),
  ];
  List<EducationalSystem> _educationalSystems =
      List.of(_fallbackEducationalSystems);
  bool _loadingEducationalSystems = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkAppVersion();
    _loadEducationalSystems();
  }

  Future<void> _loadEducationalSystems() async {
    if (_loadingEducationalSystems) return;
    setState(() => _loadingEducationalSystems = true);
    try {
      final authRepo = ref.read(authRepositoryProvider);
      final result = await authRepo.getEducationalSystems();
      if (!mounted) return;
      if (result.success &&
          result.data != null &&
          result.data!.isNotEmpty) {
        setState(() => _educationalSystems = result.data!);
      }
    } catch (e) {
      debugPrint('[LoginScreen] loadEducationalSystems error: $e');
    } finally {
      if (mounted) setState(() => _loadingEducationalSystems = false);
    }
  }

  /// Returns true if [remote] is a higher version than [local].
  /// Segment-wise compare so 1.1.10 > 1.1.9.
  bool _isVersionHigher(String remote, String local) {
    final rParts = remote.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final lParts = local.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final len = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (int i = 0; i < len; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }

  Future<void> _checkAppVersion() async {
    try {
      final fbVersion = await FirestoreCollections.getAppVersion();
      if (fbVersion == null) return;
      ref.read(appStateProvider.notifier).setFireBaseAppVersion(fbVersion);
      // Force update only if remote > local
      if (_isVersionHigher(fbVersion, AppConstants.localAppVersion)) {
        debugPrint(
          '[LoginScreen] Version gate: local=${AppConstants.localAppVersion}, remote=$fbVersion → force update',
        );
        if (mounted) {
          context.go(RouteNames.forceUpdate);
        }
      }
    } catch (e) {
      debugPrint('[LoginScreen] version check failed: $e');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginMobileCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _registerFirstNameCtrl.dispose();
    _registerLastNameCtrl.dispose();
    _registerMobileCtrl.dispose();
    _registerPasswordCtrl.dispose();
    _registerConfirmPasswordCtrl.dispose();
    _registerParentMobileCtrl.dispose();
    _registerEmailCtrl.dispose();
    _registerSchoolCtrl.dispose();
    _registerYearCtrl.dispose();
    _internalUsernameCtrl.dispose();
    _internalPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final authRepo = ref.read(authRepositoryProvider);
      debugPrint('╔═══════════════════════════════════════════╗');
      debugPrint('║ LOGIN SCREEN: _handleLogin called          ║');
      debugPrint('║ mobile: ${_loginMobileCtrl.text.trim()}');
      debugPrint('║ accountType: $_loginAccountType');
      debugPrint('╚═══════════════════════════════════════════╝');
      final result = await authRepo.login(
        mobile: _loginMobileCtrl.text.trim(),
        password: _loginPasswordCtrl.text.trim(),
        accountType: _loginAccountType,
      );

      debugPrint('[LoginScreen] LOGIN result → success: ${result.success}');
      debugPrint('[LoginScreen] LOGIN result → state: ${result.state}');
      debugPrint('[LoginScreen] LOGIN result → message: ${result.message}');
      debugPrint('[LoginScreen] LOGIN result → data: ${result.data}');
      debugPrint('[LoginScreen] LOGIN result → reason: ${result.reason}');

      if (!mounted) return;

      if (result.success && result.data != null) {
        final data = result.data!;
        debugPrint('[LoginScreen] LOGIN SUCCESS → data keys: ${data.keys.toList()}');
        debugPrint('[LoginScreen] LOGIN SUCCESS → student_id: ${data['student_id']}');
        debugPrint('[LoginScreen] LOGIN SUCCESS → student_name: ${data['student_name']}');
        debugPrint('[LoginScreen] LOGIN SUCCESS → student_mobile: ${data['student_mobile']}');
        debugPrint('[LoginScreen] LOGIN SUCCESS → educational_system: ${data['educational_system']}');
        debugPrint('[LoginScreen] LOGIN SUCCESS → student_email: ${data['student_email']}');

        // Firebase auth (non-blocking — don't prevent login on failure)
        dynamic user;
        try {
          await FirebaseAuthManager.instance.signInWithEmailAndPassword(
            mobile: _loginMobileCtrl.text.trim(),
            password: _loginPasswordCtrl.text.trim(),
          );
          user = FirebaseAuthManager.instance.currentUser;
          if (user != null) {
            await FirebaseAuthManager.instance.createOrUpdateUserDoc(
              uid: user.uid,
              email: data['student_email']?.toString() ?? data['email']?.toString() ?? '',
              displayName: data['student_name']?.toString() ?? data['name']?.toString() ?? '',
              phoneNumber: _loginMobileCtrl.text.trim(),
              educationalSystem: data['educational_system']?.toString() ?? '',
              parentMobile: data['parent_mobile']?.toString() ?? '',
              accountType: _loginAccountType,
              studentId: _safeInt(data['student_id']) ?? _safeInt(data['id']) ?? 0,
            );

            // Register this device's FCM token under user/{uid}/fcm_tokens
            // so the backend (get_users_with_phone_numbers) can deliver pushes.
            unawaited(PushNotificationService.instance.syncFcmTokenToFirestore(
              uid: user.uid,
              studentId: _safeInt(data['student_id']) ?? _safeInt(data['id']) ?? 0,
              mobile: _loginMobileCtrl.text.trim(),
            ));
          }
        } catch (e) {
          debugPrint('Firebase auth error (non-blocking): $e');
        }

        final name = data['student_name']?.toString() ?? data['name']?.toString() ?? '';
        final isParent = _loginAccountType == AppConstants.accountTypeParent;

        await ref.read(appStateProvider.notifier).setLoginData(
              studentID: _safeInt(data['student_id']) ?? _safeInt(data['id']) ?? 0,
              studentName: name,
              studentMobile: _loginMobileCtrl.text.trim(),
              walletBalance: _safeInt(data['wallet_balance']) ?? _safeInt(data['wallet']) ?? 0,
              parentmobile: data['parent_mobile']?.toString() ?? '',
              email: data['student_email']?.toString() ?? data['email']?.toString() ?? '',
              educationalsystem: data['educational_system']?.toString() ?? '',
              firstletter: data['first_letter']?.toString() ?? (name.isNotEmpty ? name[0].toUpperCase() : ''),
              lastletter: data['last_letter']?.toString() ?? (name.split(' ').length > 1
                  ? name.split(' ').last[0].toUpperCase()
                  : ''),
              prParentMobile: isParent ? _loginMobileCtrl.text.trim() : '',
              studentParentFlag: isParent,
            );

        // Record activity (non-blocking)
        try {
          if (user != null) {
            await FirestoreCollections.recordActivity(
              uid: user.uid,
              studentId: ref.read(appStateProvider).studentID,
              studentName: ref.read(appStateProvider).studentName,
              studentMobile: ref.read(appStateProvider).studentMobile,
              activity: AppConstants.activityLogin,
            );
          }
        } catch (e) {
          debugPrint('Activity recording error: $e');
        }

        if (!mounted) return;

        if (isParent) {
          context.go(RouteNames.chooseStudent);
        } else {
          context.go(RouteNames.homePage);
        }
      } else {
        // Map PRD-specific states to user-friendly messages
        debugPrint('[LoginScreen] LOGIN FAILED → state: ${result.state}, message: ${result.message}');
        final msg = result.message ?? '';
        final stateMsg = result.state ?? '';
        debugPrint('[LoginScreen] LOGIN FAILED → switching on: "${stateMsg.isNotEmpty ? stateMsg : msg}"');
        String errorMsg;
        switch (stateMsg.isNotEmpty ? stateMsg : msg) {
          case 'wrong_password':
            errorMsg = 'Incorrect password. Please try again.';
            break;
          case 'user_does_not_exist':
            errorMsg = 'Account not found. Please register first.';
            break;
          case 'needs_to_register':
            errorMsg = 'You need to complete registration first.';
            break;
          case 'parent_not_verified':
            errorMsg = 'Parent account not verified. Please verify via WhatsApp.';
            break;
          default:
            errorMsg = msg.isNotEmpty ? msg : 'Login failed. Please try again.';
        }
        _showError(errorMsg);
      }
    } catch (e) {
      _showError('An error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleRegister() async {
    // Validate currently mounted fields (only current step is in the tree)
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;

    // Step 0 → check mobiles differ when we have the parent mobile,
    // but actual parent mobile lives in step 2. Just advance.
    if (_registerStep < 2) {
      setState(() => _registerStep++);
      return;
    }

    // Final step — additional cross-field checks
    if (_registerMobileCtrl.text.trim() ==
        _registerParentMobileCtrl.text.trim()) {
      _showError('Student and Parent Mobile cannot be the same!');
      return;
    }
    if (_registerEducationalSystem.isEmpty) {
      _showError('Please choose an Educational System');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authRepo = ref.read(authRepositoryProvider);

      // Send WA code first (PRD flow)
      debugPrint('╔═══════════════════════════════════════════╗');
      debugPrint('║ REGISTER: Sending WA code                 ║');
      debugPrint('║ mobile: ${_registerMobileCtrl.text.trim()}');
      debugPrint('║ eduSystem: $_registerEducationalSystem');
      debugPrint('╚═══════════════════════════════════════════╝');
      final waResult = await authRepo.sendWaCode(
        mobile: _registerMobileCtrl.text.trim(),
        accountType: AppConstants.accountTypeStudent,
        email: _registerEmailCtrl.text.trim(),
      );

      debugPrint('[LoginScreen] REGISTER sendWaCode result → success: ${waResult.success}, state: ${waResult.state}, delivery_method: ${waResult.data?['delivery_method']}');

      if (!mounted) return;

      if (waResult.success) {
        final email = _registerEmailCtrl.text.trim();
        final deliveryMethod =
            waResult.data?['delivery_method']?.toString() ?? 'whatsapp';

        // Inform the user where the code was actually sent.
        if (deliveryMethod == 'email') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'WhatsApp unavailable — verification code was emailed to $email',
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }

        final regData = {
          'studentName':
              '${_registerFirstNameCtrl.text.trim()} ${_registerLastNameCtrl.text.trim()}'
                  .trim(),
          'studentMobile': _registerMobileCtrl.text.trim(),
          'parentMobile': _registerParentMobileCtrl.text.trim(),
          'studentEmail': email,
          'schoolName': _registerSchoolCtrl.text.trim(),
          'schoolYear': _registerYearCtrl.text.trim(),
          'educationalSystem': _registerEducationalSystem,
          'password': _registerPasswordCtrl.text.trim(),
        };
        debugPrint('[LoginScreen] REGISTER → navigating to OTP with registrationData: $regData');
        // Navigate to OTP screen — student account will be created AFTER code is confirmed (PRD flow)
        context.go(RouteNames.whatsappConfirm, extra: {
          'mobile': _registerMobileCtrl.text.trim(),
          'accountType': AppConstants.accountTypeStudent,
          'registrationData': regData,
          'email': email,
          'deliveryMethod': deliveryMethod,
        });
      } else {
        final msg = waResult.state ?? waResult.message ?? '';
        debugPrint('[LoginScreen] REGISTER sendWaCode FAILED → msg: $msg');
        if (msg == 'account_already_exists') {
          _showError('Account already exists!');
        } else {
          _showError('Failed to send verification code. Please try again.');
        }
      }
    } catch (e) {
      _showError('An error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleInternalLogin() async {
    if (!(_internalFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final result = await repo.login(
        username: _internalUsernameCtrl.text.trim(),
        password: _internalPasswordCtrl.text.trim(),
      );

      if (!mounted) return;

      if (result.success && result.data != null) {
        final data = result.data!;
        final roles = (data['roles'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            [];
        final username = data['username']?.toString() ??
            _internalUsernameCtrl.text.trim();
        await ref.read(appStateProvider.notifier).setInternalLogin(
              username: username,
              code: int.tryParse(data['code']?.toString() ?? '') ?? 0,
              adminFlag: int.tryParse(data['admin_flag']?.toString() ?? '') ?? 0,
              centerName: data['center_name']?.toString() ?? '',
              roles: roles,
            );

        // Register FCM token immediately so admin receives notifications
        _registerInternalFcmToken(repo, username);

        if (mounted) context.go(RouteNames.internalDashboard);
      } else {
        _showError(result.message ?? 'Login failed');
      }
    } catch (e) {
      _showError('An error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Fire-and-forget FCM token registration for internal system user
  void _registerInternalFcmToken(
      InternalSystemRepository repo, String username) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;

      await repo.registerFcmToken(
        username: username,
        fcmToken: token,
        deviceType: Platform.isIOS ? 'iOS' : 'Android',
      );
      await ref.read(appStateProvider.notifier).setInternalFcmToken(token);
      debugPrint('[Login] Internal FCM token registered');
    } catch (e) {
      debugPrint('[Login] Internal FCM registration failed: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      message: 'Please wait...',
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              // Header
              _buildHeader().animate().fadeIn(duration: 400.ms),

              // Tabs
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelStyle: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  unselectedLabelStyle: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                  splashBorderRadius: BorderRadius.circular(10),
                  tabs: const [
                    Tab(text: 'Login'),
                    Tab(text: 'Register'),
                    Tab(text: 'Internal'),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildLoginTab(),
                    _buildRegisterTab(),
                    _buildInternalTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      child: Column(
        children: [
          // OGS Logo
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/ogshub.jpg',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'OGS Center',
            style: AppTextStyles.headlineMedium.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Welcome back!',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Form(
        key: _loginFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),

            AppTextField(
              label: 'Mobile Number',
              hint: '01XXXXXXXXX',
              controller: _loginMobileCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.mobile,
              prefixIcon: const Icon(Icons.phone_android_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),

            const SizedBox(height: 16),

            AppTextField(
              label: 'Password',
              controller: _loginPasswordCtrl,
              obscureText: true,
              validator: Validators.password,
              prefixIcon: const Icon(Icons.lock_rounded, size: 20),
              textInputAction: TextInputAction.done,
            ),

            const SizedBox(height: 12),

            // Forgot password
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => ForgotPasswordSheet.show(context),
                child: Text(
                  'Forgot Password?',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.accent,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            AppButton(
              label: 'Sign In',
              onPressed: _handleLogin,
              isLoading: _isLoading,
              icon: Icons.login_rounded,
            ),

            const SizedBox(height: 16),

            // Contact support
            Center(
              child: TextButton.icon(
                onPressed: () => _showContactDialog(context),
                icon: const Icon(Icons.headset_mic_rounded, size: 18),
                label: const Text('Need Help?'),
              ),
            ),
          ]
              .animate(interval: 50.ms)
              .fadeIn(duration: 300.ms),
        ),
      ),
    );
  }

  Widget _buildRegisterTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Form(
        key: _registerFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // Step indicator
            _buildStepIndicator(),
            const SizedBox(height: 20),

            Text(
              _registerStepTitle(_registerStep),
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _registerStepSubtitle(_registerStep),
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),

            // Step content
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              layoutBuilder: (currentChild, previousChildren) =>
                  currentChild ?? const SizedBox.shrink(),
              child: _buildRegisterStepContent(),
            ),

            const SizedBox(height: 24),

            // Navigation buttons
            Row(
              children: [
                if (_registerStep > 0)
                  Expanded(
                    child: AppButton(
                      label: 'Back',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => setState(() => _registerStep--),
                    ),
                  ),
                if (_registerStep > 0) const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: _registerStep < 2 ? 'Continue' : 'Create Account',
                    onPressed: _handleRegister,
                    isLoading: _isLoading && _registerStep == 2,
                    icon: _registerStep < 2
                        ? Icons.arrow_forward_rounded
                        : Icons.person_add_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),
          ]
              .animate(interval: 30.ms)
              .fadeIn(duration: 250.ms),
        ),
      ),
    );
  }

  String _registerStepTitle(int step) {
    switch (step) {
      case 0:
        return 'Personal Info';
      case 1:
        return 'Account Security';
      case 2:
      default:
        return 'Contact & Education';
    }
  }

  String _registerStepSubtitle(int step) {
    switch (step) {
      case 0:
        return 'Enter your name and mobile number';
      case 1:
        return 'Choose a password to secure your account';
      case 2:
      default:
        return 'Parent, email and school details';
    }
  }

  Widget _buildStepIndicator() {
    return Row(
      children: List.generate(3, (i) {
        final isActive = i <= _registerStep;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
            decoration: BoxDecoration(
              color: isActive ? AppColors.accent : AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildRegisterStepContent() {
    switch (_registerStep) {
      case 0:
        return Column(
          key: const ValueKey(0),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'First Name',
              controller: _registerFirstNameCtrl,
              validator: Validators.compose([
                Validators.name,
                (v) => Validators.noQuotes(v, 'First Name'),
              ]),
              prefixIcon: const Icon(Icons.person_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Last Name',
              controller: _registerLastNameCtrl,
              validator: Validators.compose([
                Validators.name,
                (v) => Validators.noQuotes(v, 'Last Name'),
              ]),
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Student Mobile',
              hint: '01XXXXXXXXX',
              controller: _registerMobileCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.mobile,
              prefixIcon:
                  const Icon(Icons.phone_android_rounded, size: 20),
              textInputAction: TextInputAction.done,
            ),
          ],
        );

      case 1:
        return Column(
          key: const ValueKey(1),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Password',
              controller: _registerPasswordCtrl,
              obscureText: true,
              validator: Validators.password,
              prefixIcon: const Icon(Icons.lock_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Confirm Password',
              controller: _registerConfirmPasswordCtrl,
              obscureText: true,
              validator: (value) =>
                  Validators.confirmPassword(value, _registerPasswordCtrl.text),
              prefixIcon:
                  const Icon(Icons.lock_outline_rounded, size: 20),
              textInputAction: TextInputAction.done,
            ),
          ],
        );

      case 2:
      default:
        return Column(
          key: const ValueKey(2),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Parent Mobile',
              hint: '01XXXXXXXXX',
              controller: _registerParentMobileCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.mobile,
              prefixIcon:
                  const Icon(Icons.family_restroom_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Student Email',
              controller: _registerEmailCtrl,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.compose([
                Validators.email,
                (v) => Validators.noQuotes(v, 'Email'),
              ]),
              prefixIcon: const Icon(Icons.email_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'School Name',
              controller: _registerSchoolCtrl,
              validator: Validators.compose([
                (v) => (v == null || v.trim().isEmpty)
                    ? 'School Name is required'
                    : null,
                (v) => Validators.noQuotes(v, 'School Name'),
              ]),
              prefixIcon: const Icon(Icons.school_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'School Year',
              controller: _registerYearCtrl,
              validator: Validators.compose([
                (v) => (v == null || v.trim().isEmpty)
                    ? 'School Year is required'
                    : null,
                (v) => Validators.noQuotes(v, 'School Year'),
              ]),
              prefixIcon:
                  const Icon(Icons.calendar_today_rounded, size: 20),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 18),
            _buildEducationalSystemBlocks(),
          ],
        );
    }
  }

  Widget _buildEducationalSystemBlocks() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.cast_for_education_rounded,
                size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Text('Educational System', style: AppTextStyles.labelLarge),
            if (_loadingEducationalSystems) ...[
              const SizedBox(width: 8),
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Select one of the following',
          style: AppTextStyles.bodySmall
              .copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _educationalSystems.map((system) {
            final isSelected = _registerEducationalSystem == system.name;
            return GestureDetector(
              onTap: () => setState(
                  () => _registerEducationalSystem = system.name),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color:
                      isSelected ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.divider,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  system.name,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected
                        ? AppColors.textOnPrimary
                        : AppColors.textPrimary,
                    fontWeight:
                        isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildInternalTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Form(
        key: _internalFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.admin_panel_settings_rounded,
                      color: AppColors.primary, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Internal system access for staff members',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppTextField(
              label: 'Username',
              hint: 'Enter your username',
              controller: _internalUsernameCtrl,
              prefixIcon: const Icon(Icons.person_rounded, size: 20),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter your username';
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Password',
              controller: _internalPasswordCtrl,
              obscureText: true,
              prefixIcon: const Icon(Icons.lock_rounded, size: 20),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter your password';
                }
                return null;
              },
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Sign In',
              onPressed: _handleInternalLogin,
              isLoading: _isLoading,
              icon: Icons.login_rounded,
            ),
            const SizedBox(height: 32),
          ]
              .animate(interval: 50.ms)
              .fadeIn(duration: 300.ms),
        ),
      ),
    );
  }

  void _showContactDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Contact Support', style: AppTextStyles.titleLarge),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.phone_rounded, color: AppColors.primary),
              title: const Text('Call Us'),
              subtitle: const Text('+2 0100 000 0000'),
              onTap: () {/* url_launcher */},
            ),
            ListTile(
              leading: Icon(Icons.chat_rounded, color: Colors.green.shade600),
              title: const Text('WhatsApp'),
              subtitle: const Text('+2 0100 000 0000'),
              onTap: () {/* url_launcher */},
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _AccountTypeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _AccountTypeChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.divider,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected
                    ? AppColors.textOnPrimary
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: AppTextStyles.labelLarge.copyWith(
                  color: isSelected
                      ? AppColors.textOnPrimary
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
