import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/auth/firebase_auth_manager.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/models/class_model.dart';
import '../../../shared/models/instapay_account_model.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/instapay_account_tile.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../../shared/widgets/response_sheet.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../classes/data/classes_repository.dart';
import '../data/registration_repository.dart';

/// Registration Request screen — Paid (MULTIPART) or Free (JSON)
///
/// PRD: No class_group dropdown on page — classgroup comes from widget param.
/// Two paths: Paid (MULTIPART with InstaPay image) and Free (JSON with only
/// class_id + student_id). On success: fires push notification + writes
/// Firestore notification doc. Navigates to SuccWidget.
class RegistrationRequestScreen extends ConsumerStatefulWidget {
  final ClassModel classModel;

  const RegistrationRequestScreen({
    super.key,
    required this.classModel,
  });

  @override
  ConsumerState<RegistrationRequestScreen> createState() =>
      _RegistrationRequestScreenState();
}

class _RegistrationRequestScreenState
    extends ConsumerState<RegistrationRequestScreen> {
  bool _isLoading = false;


  // Stepper (paid flow)
  int _currentStep = 0;
  static const _stepLabels = ['Payment', 'Details', 'Summary'];

  // Stepper (free / skip-payment flow)
  int _currentFreeStep = 0;
  static const _freeStepLabels = ['Details', 'Confirm'];

  // InstaPay accounts
  List<InstaPayAccountModel> _instaPayAccounts = [];
  bool _loadingAccounts = true;

  // Class groups
  List<String> _classGroups = [];
  String? _selectedGroup;
  bool _loadingGroups = false;

  // Image & OCR
  File? _screenshotImage;
  bool _parsingImage = false;
  final _formKey = GlobalKey<FormState>();

  // 6 read-only OCR TextFormField controllers
  final _totalAmountCtrl = TextEditingController();
  final _transactionDateCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();
  final _ogsAccountCtrl = TextEditingController();
  final _transactionApprovedCtrl = TextEditingController();

  final _notesController = TextEditingController();

  /// Truly free class — no payment path at all
  bool get _isFreeClass =>
      widget.classModel.paymentType.toLowerCase() == 'free' ||
      widget.classModel.budget == 0;


  /// Returns green if [successWhen] is true, red if value is non-default but
  /// fails the check, or null for default/empty values.
  Color? _ocrFieldColor(String value, {required bool Function(String) successWhen}) {
    if (value.isEmpty || value == 'No Image Uploaded' || value == '0') return null;
    return successWhen(value) ? AppColors.success : AppColors.error;
  }

  @override
  void initState() {
    super.initState();
    _loadClassGroups();
    // Load InstaPay accounts for paid classes and optional-payment classes
    if (!_isFreeClass) {
      _loadInstaPayAccounts();
    }
  }

  Future<void> _loadClassGroups() async {
    setState(() => _loadingGroups = true);
    try {
      final repo = ref.read(classesRepositoryProvider);
      final result = await repo.getClassGroup(
        classId: widget.classModel.classId,
      );
      if (mounted) {
        setState(() {
          _classGroups = result.data ?? [];
          // Pre-select the group passed from the bottom sheet
          if (widget.classModel.classGroup.isNotEmpty &&
              _classGroups.contains(widget.classModel.classGroup)) {
            _selectedGroup = widget.classModel.classGroup;
          } else if (_classGroups.isNotEmpty) {
            _selectedGroup = _classGroups.first;
          }
          _loadingGroups = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          // Fallback to widget param if available
          if (widget.classModel.classGroup.isNotEmpty) {
            _classGroups = [widget.classModel.classGroup];
            _selectedGroup = widget.classModel.classGroup;
          }
          _loadingGroups = false;
        });
      }
    }
  }

  Future<void> _loadInstaPayAccounts() async {
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final result = await repo.getInstaPayAccounts();

      if (mounted) {
        setState(() {
          _instaPayAccounts = result.data ?? [];
          _loadingAccounts = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAccounts = false);
    }
  }

  // -- Gallery-only image picker ------------------------------------
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    if (picked != null) {
      _parseInstapayScreenshot(File(picked.path));
    }
  }

  /// Upload image to OCR endpoint and auto-fill the 6 read-only fields
  Future<void> _parseInstapayScreenshot(File file) async {
    setState(() {
      _screenshotImage = file;
      _parsingImage = true;
      _totalAmountCtrl.clear();
      _transactionDateCtrl.clear();
      _referenceCtrl.clear();
      _statusCtrl.clear();
      _ogsAccountCtrl.clear();
      _transactionApprovedCtrl.clear();
    });

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(attendanceRepositoryProvider);
      final result = await repo.parseInstapayImage(
        imageFile: file,
        studentId: appState.studentID,
        classId: widget.classModel.classId,
      );

      if (mounted && result.success && result.data != null) {
        final data = result.data!;
        final totalAmount = data['total_amount']?.toString() ?? '';
        if (totalAmount == 'Not Found' || totalAmount.isEmpty) {
          _resetOcrFields();
          _showSnack('Kindly upload clear image');
        } else {
          setState(() {
            _totalAmountCtrl.text = totalAmount;
            _transactionDateCtrl.text = data['date']?.toString() ?? '';
            _referenceCtrl.text = data['reference']?.toString() ?? '';
            _statusCtrl.text = data['transaction_approved']?.toString() ?? '';
            _ogsAccountCtrl.text =
                data['ogs_account_found']?.toString() ?? '';
            _transactionApprovedCtrl.text =
                data['transaction_approved']?.toString() ?? '';
          });
        }
      } else if (mounted) {
        _resetOcrFields();
        _showSnack('Kindly upload clear image');
      }
    } catch (e) {
      debugPrint('[RegistrationRequest] parseImage error: $e');
      if (mounted) {
        _resetOcrFields();
        _showSnack('Kindly upload clear image');
      }
    } finally {
      if (mounted) setState(() => _parsingImage = false);
    }
  }

  // -- Validation (PRD-style) ---------------------------------------
  bool _validatePaidForm() {
    if (!_formKey.currentState!.validate()) return false;

    if (_statusCtrl.text.trim() == 'Not Found') {
      _showSnack('Invalid Image - please upload a valid receipt.');
      return false;
    }

    if (_totalAmountCtrl.text.trim() == '0') {
      _showSnack('Something Missing in the uploaded image.');
      return false;
    }

    final requiredFields = [
      _totalAmountCtrl.text.trim(),
      _transactionDateCtrl.text.trim(),
      _referenceCtrl.text.trim(),
    ];
    if (requiredFields.any((f) => f.isEmpty)) {
      _showSnack('Something Missing - upload a clearer receipt.');
      return false;
    }

    if (_ogsAccountCtrl.text.trim() != 'Exist') {
      _showSnack('OGS account not verified.');
      return false;
    }

    // Validate paid amount >= minClassFees
    final minFees = widget.classModel.minClassFees;
    if (minFees > 0) {
      final paidAmount = int.tryParse(_totalAmountCtrl.text.trim()) ?? 0;
      if (paidAmount < minFees) {
        _showSnack('Minimum payment is $minFees EGP. You paid $paidAmount EGP.');
        return false;
      }
    }

    return true;
  }

  /// Convert OCR date "dd MMM yyyy hh:mm a" → "yyyy-MM-dd HH:mm"
  String _formatTransactionDate(String raw) {
    if (raw.isEmpty || raw == 'No Image Uploaded') return raw;
    try {
      final parsed = DateFormat('dd MMM yyyy hh:mm a').parse(raw);
      return DateFormat('yyyy-MM-dd HH:mm').format(parsed);
    } catch (_) {
      return raw;
    }
  }

  void _resetOcrFields() {
    setState(() {
      _screenshotImage = null;
      _totalAmountCtrl.text = '0';
      _transactionDateCtrl.text = 'No Image Uploaded';
      _referenceCtrl.text = 'No Image Uploaded';
      _statusCtrl.text = 'No Image Uploaded';
      _ogsAccountCtrl.text = 'No Image Uploaded';
      _transactionApprovedCtrl.text = 'No Image Uploaded';
    });
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  // -- Submit FREE / skip-payment registration -----------------------
  // Uses the SAME MULTIPART endpoint as paid, with money_paid=0
  // so the backend receives form fields via request.form.get().
  Future<void> _submitFree() async {
    setState(() => _isLoading = true);

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(registrationRepositoryProvider);

      // Backend free-path condition: transaction_status == 'No Image Uploaded' && money_paid == 0
      // When matched the backend generates its own transaction_date and sets reference to 0.
      final result = await repo.requestRegistration(
        classId: widget.classModel.classId,
        studentId: appState.studentID,
        moneyPaid: '0',
        notes: _notesController.text.trim(),
        transactionStatus: 'No Image Uploaded',
        transactionDate: '',
        transactionReference: '0',
        classGroup: _selectedGroup ?? widget.classModel.classGroup,
        instaPayImage: null,
      );

      if (!mounted) return;

      if (result.success) {
        await _onRegistrationSuccess(appState);
      } else {
        _onRegistrationFailure(result.message);
      }
    } catch (_) {
      if (mounted) _onRegistrationFailure('An error occurred');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // -- Submit PAID registration -------------------------------------
  Future<void> _submitPaid() async {
    if (!_validatePaidForm()) return;

    setState(() => _isLoading = true);

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(registrationRepositoryProvider);

      // Format transaction date per PRD: "yyyy-MM-dd HH:mm"
      final txDate = _formatTransactionDate(_transactionDateCtrl.text.trim());

      final result = await repo.requestRegistration(
        classId: widget.classModel.classId,
        studentId: appState.studentID,
        moneyPaid: _totalAmountCtrl.text.trim(),
        notes: _notesController.text.trim(),
        transactionStatus: 'instapay',
        transactionDate: txDate,
        transactionReference: _referenceCtrl.text.trim(),
        classGroup: _selectedGroup ?? widget.classModel.classGroup,
        instaPayImage: _screenshotImage,
      );

      if (!mounted) return;

      if (result.success) {
        await _onRegistrationSuccess(appState);
      } else {
        _onRegistrationFailure(result.message);
      }
    } catch (_) {
      if (mounted) _onRegistrationFailure('An error occurred');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // -- Success handler (Firestore notification + navigate) ----------
  Future<void> _onRegistrationSuccess(dynamic appState) async {
    // 1. Record student activity
    try {
      await FirestoreCollections.recordActivity(
        studentId: appState.studentID,
        studentName: appState.studentName,
        studentMobile: appState.studentMobile,
        activity: AppConstants.activityRegister,
        classId: widget.classModel.classId,
        subject: widget.classModel.effectiveDisplayName,
      );
    } catch (_) {}

    // 2. Write Firestore notification doc (PRD: collection name is 'notification' singular)
    try {
      final currentUser = FirebaseAuthManager.instance.currentUser;
      final currentUserUid = currentUser?.uid ?? '';
      await FirebaseFirestore.instance.collection('notification').doc().set({
        'student_id': appState.studentID,
        'class_id': widget.classModel.classId,
        'subject': widget.classModel.effectiveDisplayName,
        'dr_name': widget.classModel.drName,
        'source': 'Registeration',
        'read': false,
        'title': 'Registeration',
        'content':
            'Your Request for ${widget.classModel.effectiveDisplayName} submitted successfully',
        'uid': currentUserUid,
        'time': FieldValue.serverTimestamp(),
      });
    } catch (_) {}

    // 2b. Trigger push notification via ff_user_push_notifications
    try {
      final currentUser = FirebaseAuthManager.instance.currentUser;
      if (currentUser != null) {
        final userRef = FirebaseFirestore.instance.collection('user').doc(currentUser.uid);
        await FirestoreCollections.sendUserPushNotification(
          title: 'Registeration Request',
          text: 'Your Request for ${widget.classModel.effectiveDisplayName} submitted successfully',
          userRefs: [userRef],
          sender: userRef,
          initialPageName: 'Notifications',
        );
      }
    } catch (_) {}

    // 2c. Notify admin about the new registration request
    DioClient.sendAdminNotification(
      title: 'Registration Request',
      body: '${appState.studentName} submitted a registration request for ${widget.classModel.effectiveDisplayName}',
    );

    // 3. Show success inline
    if (mounted) {
      ResponseSheet.show(
        context: context,
        isSuccess: true,
        title: 'Registration Submitted',
        message: 'Your request for ${widget.classModel.effectiveDisplayName} has been submitted successfully. You will receive a notification once approved.',
        buttonLabel: 'Go Home',
        onButtonPressed: () {
          Navigator.of(context).pop(); // close sheet
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              context.go(RouteNames.homePage);
            }
          });
        },
      );
    }
  }

  // -- Failure handler -----------------------------------------------
  void _onRegistrationFailure(String? reason) {
    if (!mounted) return;
    final appState = ref.read(appStateProvider);
    FirestoreCollections.recordActivity(
      studentId: appState.studentID,
      studentName: appState.studentName,
      studentMobile: appState.studentMobile,
      activity: AppConstants.activityRegister,
      classId: widget.classModel.classId,
      subject: widget.classModel.effectiveDisplayName,
      details: reason ?? 'Registration failed',
    ).catchError((_) {});

    ResponseSheet.show(
      context: context,
      isSuccess: false,
      title: 'Registration Failed',
      message: reason ?? 'Registration failed',
    );
  }

  @override
  void dispose() {
    _totalAmountCtrl.dispose();
    _transactionDateCtrl.dispose();
    _referenceCtrl.dispose();
    _statusCtrl.dispose();
    _ogsAccountCtrl.dispose();
    _transactionApprovedCtrl.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Registration Request'),
          centerTitle: true,
        ),
        body: _isFreeClass
            ? _buildFreeView()
            : _buildPaidView(),
      ),
    );
  }

  Widget _buildFreeView() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          _buildStepIndicator(_freeStepLabels, _currentFreeStep),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: _currentFreeStep == 0
                  ? _buildStep2Details()
                  : _buildFreeSummaryStep(),
            ),
          ),
          _buildFreeNavButtons(),
        ],
      ),
    );
  }

  Widget _buildFreeNavButtons() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SafeArea(
      top: false,
      child: Container(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_currentFreeStep > 0)
            Expanded(
              child: AppButton(
                label: 'Back',
                onPressed: () => setState(() => _currentFreeStep--),
                variant: AppButtonVariant.secondary,
              ),
            ),
          if (_currentFreeStep > 0)
            const SizedBox(width: 12),
          Expanded(
            child: _currentFreeStep < 1
                ? AppButton(
                    label: 'Next',
                    onPressed: _onNextFreeStep,
                  )
                : AppButton(
                    label: 'Submit Registration',
                    onPressed: _submitFree,
                    isLoading: _isLoading,
                  ),
          ),
        ],
      ),
      ),
    );
  }

  void _onNextFreeStep() {
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _currentFreeStep++);
  }

  Widget _buildFreeSummaryStep() {
    final cls = widget.classModel;
    return SingleChildScrollView(
      key: const ValueKey('freeSummary'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review & Confirm', style: AppTextStyles.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Please review all details before submitting your registration.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),

          _summaryCard(
            title: 'Class Information',
            icon: Icons.school_outlined,
            items: [
              _summaryRow('Subject', cls.effectiveDisplayName),
              _summaryRow('Dr.', cls.drName),
              if (cls.educationalSystem.isNotEmpty)
                _summaryRow('System', cls.educationalSystem),
              _summaryRow(
                'Payment Type',
                cls.paymentType.isNotEmpty
                    ? '${cls.paymentType[0].toUpperCase()}${cls.paymentType.substring(1)}'
                    : 'N/A',
              ),
              _summaryRow('Class Fees', '${cls.classFees} EGP'),
              _summaryRow('Total Paid', '${cls.totalPaid} EGP'),
              if (cls.refundAmount > 0)
                _summaryRow('Refund', '${cls.refundAmount} EGP'),
              _summaryRow('Remaining', '${cls.remaining > 0 ? cls.remaining : cls.classFees - cls.totalPaid} EGP'),
              if ((_selectedGroup ?? cls.classGroup).isNotEmpty)
                _summaryRow('Group', _selectedGroup ?? cls.classGroup),
            ],
          ),
          const SizedBox(height: 12),

          _summaryCard(
            title: 'Payment',
            icon: Icons.payments_outlined,
            items: [
              _summaryRow('Amount', '0 EGP'),
              _summaryRow('Status', 'No Payment Required'),
            ],
          ),
          const SizedBox(height: 12),

          if (_notesController.text.trim().isNotEmpty)
            _summaryCard(
              title: 'Additional Details',
              icon: Icons.info_outline,
              items: [
                _summaryRow('Notes', _notesController.text.trim()),
              ],
            ),

          const SizedBox(height: 16),

          // Green confirmation banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline,
                    color: AppColors.success, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'This is a free class. No payment required.',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.success),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildPaidView() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          _buildStepIndicator(_stepLabels, _currentStep),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: _buildStepContent(),
            ),
          ),
          _buildNavigationButtons(),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(List<String> labels, int step) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: List.generate(labels.length * 2 - 1, (i) {
          if (i.isOdd) {
            final stepBefore = i ~/ 2;
            return Expanded(
              child: Container(
                height: 2,
                color: stepBefore < step
                    ? AppColors.accent
                    : AppColors.divider,
              ),
            );
          }
          final stepIndex = i ~/ 2;
          final isCompleted = stepIndex < step;
          final isCurrent = stepIndex == step;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? AppColors.accent
                      : isCurrent
                          ? AppColors.primary
                          : AppColors.divider,
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '${stepIndex + 1}',
                          style: TextStyle(
                            color: isCurrent ? Colors.white : AppColors.textHint,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                labels[stepIndex],
                style: AppTextStyles.bodySmall.copyWith(
                  color: isCurrent || isCompleted
                      ? AppColors.primary
                      : AppColors.textHint,
                  fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1Payment();
      case 1:
        return _buildStep2Details();
      case 2:
        return _buildStep3Summary();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildNavigationButtons() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SafeArea(
      top: false,
      child: Container(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (_currentStep > 0)
                Expanded(
                  child: AppButton(
                    label: 'Back',
                    onPressed: () => setState(() => _currentStep--),
                    variant: AppButtonVariant.secondary,
                  ),
                ),
              if (_currentStep > 0) const SizedBox(width: 12),
              Expanded(
                child: _currentStep < 2
                    ? AppButton(
                        label: 'Next',
                        onPressed: _onNextStep,
                      )
                    : AppButton(
                        label: 'Submit Registration',
                        onPressed: _submitPaid,
                        isLoading: _isLoading,
                      ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  void _onNextStep() {
    if (_currentStep == 0) {
      if (_screenshotImage == null) {
        _showSnack('Please upload a payment screenshot');
        return;
      }
      if (_statusCtrl.text.trim() == 'Not Found') {
        _showSnack('Invalid Image - please upload a valid receipt.');
        return;
      }
    }
    setState(() => _currentStep++);
  }

  // --- Step 1: Payment (InstaPay + Upload + OCR) ---
  Widget _buildStep1Payment() {
    return SingleChildScrollView(
      key: const ValueKey('step1'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildClassSummary(),
          const SizedBox(height: 20),

          Text('InstaPay Accounts', style: AppTextStyles.titleLarge),
          const SizedBox(height: 12),
          if (_loadingAccounts)
            const Center(child: CircularProgressIndicator())
          else if (_instaPayAccounts.isEmpty)
            Text(
              'No InstaPay accounts available',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            )
          else
            ...List.generate(_instaPayAccounts.length, (i) {
              final account = _instaPayAccounts[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InstapayAccountTile(account: account),
              );
            }),

          const SizedBox(height: 20),

          Text('Upload Payment Screenshot', style: AppTextStyles.titleLarge),
          const SizedBox(height: 4),
          Text(
            'The amount, date & reference will be auto-filled from the screenshot',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          _buildImagePicker(),

          if (_parsingImage)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text('Analyzing receipt...',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // 6 read-only OCR TextFormFields
          _buildOcrField(
            controller: _totalAmountCtrl,
            label: 'Total Amount',
            icon: Icons.payments_outlined,
            textColor: _ocrFieldColor(_totalAmountCtrl.text, successWhen: (v) => v != 'Not Found' && v != '0' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_totalAmountCtrl.text, successWhen: (v) => v != 'Not Found' && v != '0' && v != 'No Image Uploaded'),
          ),
          _buildOcrField(
            controller: _transactionDateCtrl,
            label: 'Transaction Date',
            icon: Icons.calendar_today_outlined,
            textColor: _ocrFieldColor(_transactionDateCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_transactionDateCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
          ),
          _buildOcrField(
            controller: _referenceCtrl,
            label: 'Reference',
            icon: Icons.tag,
            textColor: _ocrFieldColor(_referenceCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_referenceCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
          ),
          _buildOcrField(
            controller: _statusCtrl,
            label: 'Status',
            icon: Icons.info_outline,
            textColor: _ocrFieldColor(_statusCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
            borderColor: _ocrFieldColor(_statusCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
          ),
          _buildOcrField(
            controller: _ogsAccountCtrl,
            label: 'OGS Account',
            icon: Icons.account_balance_outlined,
            textColor: _ocrFieldColor(_ogsAccountCtrl.text, successWhen: (v) => v == 'Exist'),
            borderColor: _ocrFieldColor(_ogsAccountCtrl.text, successWhen: (v) => v == 'Exist'),
          ),
          _buildOcrField(
            controller: _transactionApprovedCtrl,
            label: 'Transaction Approved',
            icon: Icons.verified_outlined,
            textColor: _ocrFieldColor(_transactionApprovedCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
            borderColor: _ocrFieldColor(_transactionApprovedCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // --- Step 2: Details (Notes + Class Group) ---
  Widget _buildStep2Details() {
    return SingleChildScrollView(
      key: const ValueKey('step2'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Additional Details', style: AppTextStyles.titleLarge),
          const SizedBox(height: 16),

          // Class Group Dropdown
          if (_loadingGroups)
            const Center(child: CircularProgressIndicator())
          else if (_classGroups.isNotEmpty)
            DropdownButtonFormField<String>(
              value: _selectedGroup,
              decoration: InputDecoration(
                labelText: 'Class Group',
                prefixIcon: const Icon(Icons.group_outlined),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.textHint),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.textHint),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
              items: _classGroups
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedGroup = val),
              validator: (val) =>
                  (val == null || val.isEmpty) ? 'Please select a group' : null,
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.group_outlined,
                      size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Class Group: ${_selectedGroup ?? widget.classModel.classGroup}',
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 16),

          AppTextField(
            controller: _notesController,
            label: 'Notes (optional)',
            hint: 'Additional notes...',
            maxLines: 3,
            prefixIcon: const Icon(Icons.notes_outlined),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // --- Step 3: Summary ---
  Widget _buildStep3Summary() {
    final cls = widget.classModel;
    return SingleChildScrollView(
      key: const ValueKey('step3'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review & Confirm', style: AppTextStyles.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Please review all details before submitting your registration.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),

          _summaryCard(
            title: 'Class Information',
            icon: Icons.school_outlined,
            items: [
              _summaryRow('Subject', cls.effectiveDisplayName),
              _summaryRow('Dr.', cls.drName),
              _summaryRow('System', cls.educationalSystem),
              _summaryRow('Payment Type', cls.paymentType.isNotEmpty
                  ? '${cls.paymentType[0].toUpperCase()}${cls.paymentType.substring(1)}'
                  : 'N/A'),
              _summaryRow('Budget', '${cls.budget} EGP'),
              if (cls.minClassFees > 0)
                _summaryRow('Min Payment', '${cls.minClassFees} EGP'),
              _summaryRow('Total Paid', '${cls.totalPaid} EGP'),
              if (cls.refundAmount > 0)
                _summaryRow('Refund', '${cls.refundAmount} EGP'),
              _summaryRow('Remaining', '${cls.remaining > 0 ? cls.remaining : (cls.budget - cls.totalPaid).toInt()} EGP'),
              if ((_selectedGroup ?? cls.classGroup).isNotEmpty)
                _summaryRow('Group', _selectedGroup ?? cls.classGroup),
            ],
          ),
          const SizedBox(height: 12),

          _summaryCard(
            title: 'Payment Details',
            icon: Icons.payments_outlined,
            items: [
              _summaryRow('Amount', _totalAmountCtrl.text),
              _summaryRow('Date', _transactionDateCtrl.text),
              _summaryRow('Reference', _referenceCtrl.text),
              _summaryRow('Status', _statusCtrl.text),
              _summaryRow('OGS Account', _ogsAccountCtrl.text),
            ],
          ),
          const SizedBox(height: 12),

          _summaryCard(
            title: 'Additional Details',
            icon: Icons.info_outline,
            items: [
              _summaryRow('Notes', _notesController.text.isEmpty ? '—' : _notesController.text),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _summaryCard({
    required String title,
    required IconData icon,
    required List<Widget> items,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(title, style: AppTextStyles.titleMedium),
            ],
          ),
          const SizedBox(height: 12),
          ...items,
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // -- Image picker tile (gallery only, with preview) -----------------
  Widget _buildImagePicker() {
    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        width: double.infinity,
        height: _screenshotImage != null ? 200 : 120,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.2),
            width: 1.5,
          ),
        ),
        child: _screenshotImage != null
            ? Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.file(
                      _screenshotImage!,
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _screenshotImage = null;
                        _totalAmountCtrl.clear();
                        _transactionDateCtrl.clear();
                        _referenceCtrl.clear();
                        _statusCtrl.clear();
                        _ogsAccountCtrl.clear();
                        _transactionApprovedCtrl.clear();
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_photo_alternate_outlined,
                      size: 40,
                      color: AppColors.primary.withValues(alpha: 0.5)),
                  const SizedBox(height: 8),
                  Text(
                    'Tap to select from gallery',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
      ),
    );
  }

  // -- Read-only OCR TextFormField ------------------------------------
  Widget _buildOcrField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    Color? textColor,
    Color? borderColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        style: textColor != null
            ? TextStyle(color: textColor, fontWeight: FontWeight.w600)
            : null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: textColor),
          filled: true,
          fillColor: borderColor != null
              ? borderColor.withValues(alpha: 0.04)
              : AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor ?? AppColors.textHint),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: borderColor ?? AppColors.textHint,
              width: borderColor != null ? 1.5 : 1.0,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: borderColor ?? AppColors.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // -- Class summary header card --------------------------------------
  Widget _buildClassSummary() {
    final cls = widget.classModel;
    final isSession = cls.paymentType.toLowerCase() == 'session';
    final group = (_selectedGroup ?? cls.classGroup).trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: icon + subject + instructor
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.school_rounded,
                    size: 22, color: AppColors.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cls.effectiveDisplayName,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                      softWrap: true,
                    ),
                    if (cls.drName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.person_outline,
                              size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Dr. ${cls.drName}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Chip row — Payment Per + System + Group (wraps gracefully)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (cls.paymentType.isNotEmpty)
                _summaryChip(
                  label:
                      'Payment Per: ${cls.paymentType[0].toUpperCase()}${cls.paymentType.substring(1)}',
                  bg: isSession
                      ? AppColors.info.withValues(alpha: 0.1)
                      : AppColors.accent.withValues(alpha: 0.15),
                  fg: isSession ? AppColors.info : AppColors.accentDark,
                ),
              if (cls.educationalSystem.isNotEmpty)
                _summaryChip(
                  label: cls.educationalSystem,
                  icon: Icons.school_outlined,
                  bg: AppColors.background,
                  fg: AppColors.textSecondary,
                ),
              if (group.isNotEmpty)
                _summaryChip(
                  label: 'Group: $group',
                  icon: Icons.group_outlined,
                  bg: AppColors.background,
                  fg: AppColors.textSecondary,
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Fees row — Fees | Min
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.divider.withValues(alpha: 0.6),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                _feeBlock('Fees', '${cls.budget} EGP'),
                if (cls.minClassFees > 0) ...[
                  Container(
                    width: 1,
                    height: 24,
                    color: AppColors.divider,
                  ),
                  _feeBlock('Min', '${cls.minClassFees} EGP'),
                ],
              ],
            ),
          ),

          // Extra details (e.g. "Payment will be paid for the whole class")
          if (cls.extraDetails.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    cls.extraDetails,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ],

          // Full Details text block (long content allowed)
          if (cls.details.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.textHint.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.description_outlined,
                          size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        'Details',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // SelectableText so long content can be copied / read fully
                  SelectableText(
                    cls.details,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _summaryChip({
    required String label,
    Color? bg,
    Color? fg,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg ?? AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg ?? AppColors.textSecondary),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: fg ?? AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _feeBlock(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.titleSmall.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
