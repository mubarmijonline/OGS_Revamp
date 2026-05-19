import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/auth/firebase_auth_manager.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_pin_field.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../data/auth_repository.dart';

/// WhatsApp OTP verification screen
class WhatsAppOTPScreen extends ConsumerStatefulWidget {
  final String mobile;
  final String accountType;
  /// If non-null, student account will be created after OTP confirmation (PRD flow).
  final Map<String, dynamic>? registrationData;
  /// Email captured at registration. Forwarded to `/send_wa_code` on resend
  /// so the backend can fall back to email if WhatsApp is unavailable.
  final String? email;
  /// Delivery method reported by the initial `/send_wa_code` call
  /// (`whatsapp` or `email`). Used to show an info banner explaining
  /// where the code was actually sent.
  final String? deliveryMethod;

  const WhatsAppOTPScreen({
    super.key,
    required this.mobile,
    required this.accountType,
    this.registrationData,
    this.email,
    this.deliveryMethod,
  });

  @override
  ConsumerState<WhatsAppOTPScreen> createState() => _WhatsAppOTPScreenState();
}

class _WhatsAppOTPScreenState extends ConsumerState<WhatsAppOTPScreen> {
  final _pinController = TextEditingController();
  bool _isLoading = false;
  static const int _countdownSeconds = 5 * 60; // 5 minutes
  int _countdown = _countdownSeconds;
  Timer? _timer;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    // If the initial /send_wa_code fell back to email, surface a one-shot
    // banner so the user knows to check their inbox instead of WhatsApp.
    if (widget.deliveryMethod == 'email') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final email = widget.email ?? '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              email.isNotEmpty
                  ? 'WhatsApp unavailable — verification code was emailed to $email'
                  : 'WhatsApp unavailable — verification code was sent via email',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      });
    }
  }

  void _startCountdown() {
    _countdown = _countdownSeconds;
    _canResend = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_countdown > 0) {
            _countdown--;
          } else {
            _canResend = true;
            timer.cancel();
            // PRD: on timer end → expire the code and navigate back
            _handleTimerExpired();
          }
        });
      }
    });
  }

  /// PRD Flow 2: When timer expires, call waCodeExpire and go back
  Future<void> _handleTimerExpired() async {
    try {
      final authRepo = ref.read(authRepositoryProvider);
      debugPrint('[OTPScreen] Timer expired — calling waCodeExpire...');
      await authRepo.waCodeExpire(mobile: widget.mobile);
    } catch (e) {
      debugPrint('[OTPScreen] waCodeExpire error (non-blocking): $e');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Code expired! Please try again.'),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go(RouteNames.loginPage);
  }

  Future<void> _handleConfirm(String pin) async {
    if (pin.length != 4) return;

    debugPrint('╔═══════════════════════════════════════════╗');
    debugPrint('║ OTP SCREEN: _handleConfirm called          ║');
    debugPrint('║ pin: $pin');
    debugPrint('║ mobile: ${widget.mobile}');
    debugPrint('║ accountType: ${widget.accountType}');
    debugPrint('║ hasRegistrationData: ${widget.registrationData != null}');
    if (widget.registrationData != null) {
      debugPrint('║ registrationData: ${widget.registrationData}');
    }
    debugPrint('╚═══════════════════════════════════════════╝');

    setState(() => _isLoading = true);

    try {
      final authRepo = ref.read(authRepositoryProvider);

      // Step 1: Confirm WA code
      debugPrint('[OTPScreen] Step 1: Confirming WA code...');
      final result = await authRepo.confirmWaCode(
        mobile: widget.mobile,
        waCode: pin,
        accountType: widget.accountType,
      );

      debugPrint('[OTPScreen] confirmWaCode result → success: ${result.success}, state: ${result.state}, message: ${result.message}');
      debugPrint('[OTPScreen] confirmWaCode result → data: ${result.data}');

      if (!mounted) return;

      if (result.success) {
        // PRD: Do NOT call waCodeExpire here! Only expire on timer end.
        // The server needs the WA verification to stay valid.

        // If registration data is present, create the student account (PRD Flow 2)
        if (widget.registrationData != null) {
          final regData = widget.registrationData!;
          debugPrint('[OTPScreen] Step 2: Creating student account...');
          debugPrint('[OTPScreen] regData: $regData');
          final createResult = await authRepo.createStudentAccount(
            studentName: regData['studentName'] ?? '',
            studentMobile: regData['studentMobile'] ?? '',
            parentMobile: regData['parentMobile'] ?? '',
            studentEmail: regData['studentEmail'] ?? '',
            schoolName: regData['schoolName'] ?? '',
            schoolYear: regData['schoolYear'] ?? '',
            educationalSystem: regData['educationalSystem'] ?? '',
            password: regData['password'] ?? '',
          );

          debugPrint('[OTPScreen] createStudentAccount result → success: ${createResult.success}');
          debugPrint('[OTPScreen] createStudentAccount result → state: ${createResult.state}');
          debugPrint('[OTPScreen] createStudentAccount result → message: ${createResult.message}');
          debugPrint('[OTPScreen] createStudentAccount result → data: ${createResult.data}');

          if (!mounted) return;

          if (createResult.success) {
            debugPrint('[OTPScreen] Step 3: Account created! Creating Firebase user...');

            // PRD: Show loading, create Firebase user, check Firestore doc count
            try {
              final email = regData['studentEmail'] ?? '';
              final mobile = regData['studentMobile'] ?? '';
              final password = regData['password'] ?? '';

              await FirebaseAuthManager.instance.signInWithEmailAndPassword(
                mobile: mobile,
                password: password,
              );
              final user = FirebaseAuthManager.instance.currentUser;
              debugPrint('[OTPScreen] Firebase user: ${user?.uid}');

              if (user != null) {
                await FirebaseAuthManager.instance.createOrUpdateUserDoc(
                  uid: user.uid,
                  email: email,
                  displayName: regData['studentName'] ?? '',
                  phoneNumber: mobile,
                  educationalSystem: regData['educationalSystem'] ?? '',
                  parentMobile: regData['parentMobile'] ?? '',
                  accountType: 'student',
                  studentId: _safeInt(createResult.data?['student_id']) ?? 0,
                );
                debugPrint('[OTPScreen] Firebase user doc created/updated');

                // PRD: Wait 2 seconds then verify Firestore doc exists
                debugPrint('[OTPScreen] Step 4: Waiting 2 seconds, then verifying Firestore doc...');
                await Future.delayed(const Duration(seconds: 2));

                final countOfEmail = await FirestoreCollections.queryUserRecordCountByEmail(email);
                debugPrint('[OTPScreen] Firestore user doc count for "$email": $countOfEmail');

                if (!mounted) return;

                if (countOfEmail >= 1) {
                  // SUCCESS — account fully created
                  debugPrint('[OTPScreen] Step 5: Account verified! Navigating to login...');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Account Created! Please login.'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  context.go(RouteNames.loginPage);
                } else {
                  // RESET ACCOUNT — Firestore doc not created properly
                  debugPrint('[OTPScreen] Firestore doc count != 1 — RESET: deleting student account...');
                  try {
                    await authRepo.deleteStudentAccount(mobile: mobile);
                    debugPrint('[OTPScreen] Student account deleted (cleanup)');
                  } catch (e) {
                    debugPrint('[OTPScreen] deleteStudentAccount cleanup error: $e');
                  }
                  if (!mounted) return;
                  _showErrorDialog('Failed to create account. Please try again.');
                  _pinController.clear();
                }
              } else {
                // Firebase user is null — should not happen, but handle
                debugPrint('[OTPScreen] Firebase user is null — RESET: deleting student account...');
                try {
                  await authRepo.deleteStudentAccount(mobile: regData['studentMobile'] ?? '');
                } catch (e) {
                  debugPrint('[OTPScreen] deleteStudentAccount cleanup error: $e');
                }
                if (!mounted) return;
                _showErrorDialog('Failed to create Firebase account. Please try again.');
                _pinController.clear();
              }
            } catch (e) {
              debugPrint('[OTPScreen] Firebase user creation error: $e');
              // RESET ACCOUNT on Firebase failure
              try {
                await authRepo.deleteStudentAccount(mobile: regData['studentMobile'] ?? '');
                debugPrint('[OTPScreen] Student account deleted after Firebase error (cleanup)');
              } catch (e2) {
                debugPrint('[OTPScreen] deleteStudentAccount cleanup error: $e2');
              }
              if (!mounted) return;
              _showErrorDialog('Failed to create account. Please try again.');
              _pinController.clear();
            }
          } else {
            final msg = createResult.state ?? '';
            debugPrint('[OTPScreen] CREATE ACCOUNT FAILED → state: "$msg", message: ${createResult.message}');
            _showError(msg == 'student_already_exists'
                ? 'Student already exists!'
                : createResult.message ?? 'Account creation failed.');
            _pinController.clear();
          }
          return;
        }

        if (!mounted) return;
        debugPrint('[OTPScreen] No registration data — navigating to login');
        context.go(RouteNames.loginPage);
      } else {
        debugPrint('[OTPScreen] CONFIRM WA CODE FAILED → message: ${result.message}');
        _showError(result.message ?? 'Invalid code. Please try again.');
        _pinController.clear();
      }
    } catch (e) {
      _showError('An error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Format remaining seconds as M:SS
  static String _formatCountdown(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  /// Safely parse a dynamic value to int
  static int? _safeInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  Future<void> _handleResend() async {
    if (!_canResend) return;

    setState(() => _isLoading = true);

    try {
      final authRepo = ref.read(authRepositoryProvider);
      final result = await authRepo.sendWaCode(
        mobile: widget.mobile,
        accountType: widget.accountType,
        email: widget.email,
      );

      if (!mounted) return;

      _startCountdown();
      final deliveryMethod =
          result.data?['delivery_method']?.toString() ?? 'whatsapp';
      final isEmail = deliveryMethod == 'email';
      final email = widget.email ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEmail
                ? (email.isNotEmpty
                    ? 'WhatsApp unavailable — code emailed to $email'
                    : 'WhatsApp unavailable — code sent via email')
                : 'Code sent successfully!',
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      _showError('Failed to resend code.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  /// PRD: AlertDialog for reset account failures
  void _showErrorDialog(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Sorry', style: AppTextStyles.titleLarge),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go(RouteNames.loginPage);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
            onPressed: () => context.go(RouteNames.loginPage),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 20),

                // WhatsApp icon
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    Icons.chat_rounded,
                    size: 40,
                    color: Colors.green.shade600,
                  ),
                ).animate().fadeIn(
                      duration: 400.ms,
                      curve: Curves.easeOut,
                    ),

                const SizedBox(height: 24),

                Text(
                  'Verify Your Number',
                  style: AppTextStyles.headlineMedium,
                ).animate().fadeIn(delay: 200.ms),

                const SizedBox(height: 8),

                Text(
                  'We sent a 4-digit code to your WhatsApp\n${widget.mobile}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ).animate().fadeIn(delay: 300.ms),

                const SizedBox(height: 40),

                // Pin input
                AppPinField(
                  controller: _pinController,
                  onCompleted: _handleConfirm,
                ).animate().fadeIn(delay: 400.ms),

                const SizedBox(height: 32),

                // Confirm button
                AppButton(
                  label: 'Verify',
                  onPressed: () => _handleConfirm(_pinController.text),
                  isLoading: _isLoading,
                ),

                const SizedBox(height: 20),

                // Resend section
                if (_canResend)
                  TextButton(
                    onPressed: _handleResend,
                    child: Text(
                      'Resend Code',
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                  )
                else
                  Text(
                    'Resend code in ${_formatCountdown(_countdown)}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
