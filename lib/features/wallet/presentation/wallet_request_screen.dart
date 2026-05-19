import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/network/dio_client.dart';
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
import '../../home/data/home_repository.dart';
import '../data/wallet_repository.dart';

/// Wallet Request screen — single-page form with OCR, per PRD.
/// Includes registered class selector for choosing which class to top up.
class WalletRequestScreen extends ConsumerStatefulWidget {
  final int classId;
  final String subject;
  final int studentId;
  final String drName;
  final String paymentType;
  final int walletBalance;

  const WalletRequestScreen({
    super.key,
    required this.classId,
    required this.subject,
    required this.studentId,
    this.drName = '',
    this.paymentType = 'session',
    this.walletBalance = 0,
  });

  @override
  ConsumerState<WalletRequestScreen> createState() =>
      _WalletRequestScreenState();
}

class _WalletRequestScreenState extends ConsumerState<WalletRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Stepper
  int _currentStep = 0;
  static const _stepLabels = ['Payment', 'Details', 'Summary'];

  // Registered class selection
  List<ClassModel> _registeredClasses = [];
  bool _loadingClasses = true;
  late int _selectedClassId;
  late String _selectedSubject;
  late String _selectedDrName;
  late int _walletBalance;
  int _classFees = 0;
  int _totalPaid = 0;
  int _remaining = 0;
  int _refundAmount = 0;

  // InstaPay accounts
  List<InstaPayAccountModel> _instaPayAccounts = [];
  bool _loadingAccounts = true;

  // Image & OCR
  File? _screenshotImage;
  bool _parsingImage = false;

  // 6 OCR read-only controllers
  final _totalAmountCtrl = TextEditingController();
  final _transactionDateCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();
  final _ogsAccountCtrl = TextEditingController();
  final _transactionApprovedCtrl = TextEditingController();

  // Editable
  final _notesController = TextEditingController();

  /// Returns green if [successWhen] is true, red if value is non-default but
  /// fails the check, or null for default/empty values.
  Color? _ocrFieldColor(String value, {required bool Function(String) successWhen}) {
    if (value.isEmpty || value == 'No Image Uploaded' || value == '0') return null;
    return successWhen(value) ? AppColors.success : AppColors.error;
  }

  @override
  void initState() {
    super.initState();
    _selectedClassId = widget.classId;
    _selectedSubject = widget.subject;
    _selectedDrName = widget.drName;
    _walletBalance = widget.walletBalance;
    _loadInstaPayAccounts();
    _loadRegisteredClasses();
  }

  /// Load registered classes for the class selector dropdown
  Future<void> _loadRegisteredClasses() async {
    try {
      final appState = ref.read(appStateProvider);
      final homeRepo = ref.read(homeRepositoryProvider);
      final result = await homeRepo.getRegisteredClasses(
        studentId: appState.studentID,
      );
      if (mounted && result.success && result.data != null) {
        // Filter to session-based classes (wallet is for session payment type)
        final sessionClasses = result.data!
            .where((c) => c.paymentType.toLowerCase() == 'session')
            .toList();
        setState(() {
          _registeredClasses = sessionClasses;
          _loadingClasses = false;
          // Update classFees/totalPaid from the selected class
          final selected = sessionClasses.where((c) => c.classId == _selectedClassId);
          if (selected.isNotEmpty) {
            _classFees = selected.first.classFees;
            _totalPaid = selected.first.totalPaid;
            _remaining = selected.first.remaining;
            _refundAmount = selected.first.refundAmount;
          }
        });
      } else {
        if (mounted) setState(() => _loadingClasses = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingClasses = false);
    }
  }

  /// Refresh wallet balance for the selected class
  Future<void> _refreshWalletBalance() async {
    try {
      final homeRepo = ref.read(homeRepositoryProvider);
      final result = await homeRepo.getWalletBalance(
        studentId: widget.studentId,
        classId: _selectedClassId,
      );
      if (mounted && result.data != null) {
        setState(() => _walletBalance = result.data!);
      }
    } catch (_) {}
  }

  /// Handle class selection change
  void _onClassSelected(ClassModel cls) {
    if (cls.classId == _selectedClassId) return;
    setState(() {
      _selectedClassId = cls.classId;
      _selectedSubject = cls.effectiveDisplayName;
      _selectedDrName = cls.drName;
      _classFees = cls.classFees;
      _totalPaid = cls.totalPaid;
      _remaining = cls.remaining;
      _refundAmount = cls.refundAmount;
    });
    _refreshWalletBalance();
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

  Future<void> _pickAndParseImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    setState(() {
      _screenshotImage = file;
      _parsingImage = true;
      // Clear previous OCR results
      _totalAmountCtrl.clear();
      _transactionDateCtrl.clear();
      _referenceCtrl.clear();
      _statusCtrl.clear();
      _ogsAccountCtrl.clear();
      _transactionApprovedCtrl.clear();
    });

    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final result = await repo.parseInstapayImage(
        imageFile: file,
        studentId: widget.studentId,
        classId: _selectedClassId,
      );

      if (mounted && result.success && result.data != null) {
        final data = result.data!;
        final totalAmount = data['total_amount']?.toString() ?? '';
        if (totalAmount == 'Not Found' || totalAmount.isEmpty) {
          _resetOcrFields();
          _showSnackBar('Kindly upload clear image');
        } else {
          setState(() {
            _totalAmountCtrl.text = totalAmount;
            _transactionDateCtrl.text = data['date']?.toString() ?? '';
            _referenceCtrl.text = data['reference']?.toString() ?? '';
            _statusCtrl.text = data['transaction_approved']?.toString() ?? '';
            _ogsAccountCtrl.text = data['ogs_account_found']?.toString() ?? '';
            _transactionApprovedCtrl.text =
                data['transaction_approved']?.toString() ?? '';
          });
        }
      } else if (mounted) {
        _resetOcrFields();
        _showSnackBar('Kindly upload clear image');
      }
    } catch (e) {
      debugPrint('[WalletRequest] parseImage error: $e');
      if (mounted) {
        _resetOcrFields();
        _showSnackBar('Kindly upload clear image');
      }
    } finally {
      if (mounted) setState(() => _parsingImage = false);
    }
  }

  Future<void> _submit() async {
    // 1. formKey validate
    if (!_formKey.currentState!.validate()) return;

    // Ensure a class is selected
    if (_selectedClassId == 0) {
      _showSnackBar('Please select a class');
      return;
    }

    // PRD: Image is required
    if (_screenshotImage == null) {
      _showSnackBar('Please upload a transaction screenshot');
      return;
    }

    // 2. amount == "0" → snackbar
    final amount = _totalAmountCtrl.text.trim();
    if (amount == '0' || amount.isEmpty) {
      _showSnackBar('Please enter a valid amount');
      return;
    }

    // PRD: status/amount == "Not Found" → "Invalid Image"
    final transDate = _transactionDateCtrl.text.trim();
    final transRef = _referenceCtrl.text.trim();
    if (amount == 'Not Found' || _statusCtrl.text.trim() == 'Not Found') {
      _showSnackBar('Invalid Image');
      return;
    }

    // 3. check all 3 OCR fields filled → "Something Missing"
    if (transDate.isEmpty || transRef.isEmpty ||
        transDate == 'Not Found' || transRef == 'Not Found') {
      _showSnackBar('Something Missing');
      return;
    }

    // PRD: check status != "Transaction Approved"
    final txStatus = _statusCtrl.text.trim();
    if (txStatus.isNotEmpty && txStatus != 'Transaction Approved') {
      _showSnackBar('Transaction status is not approved');
      return;
    }

    // PRD: check ogs_account == "Exist"
    final ogsAccount = _ogsAccountCtrl.text.trim();
    if (ogsAccount != 'Exist') {
      _showSnackBar('InstaPay account not linked to OGS HUB');
      return;
    }

    // 4. Submit API call
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(walletRepositoryProvider);
      final result = await repo.requestWallet(
        classId: _selectedClassId,
        studentId: widget.studentId,
        moneyPaid: amount,
        notes: _notesController.text.trim(),
        transactionStatus: 'instapay',
        transactionDate: transDate,
        transactionReference: transRef,
        instaPayImage: _screenshotImage,
      );

      if (!mounted) return;

      // Record activity with correct label
      final appState = ref.read(appStateProvider);
      try {
        await FirestoreCollections.recordActivity(
          studentId: appState.studentID,
          studentName: appState.studentName,
          studentMobile: appState.studentMobile,
          activity: AppConstants.activityRequestWallet,
          classId: _selectedClassId,
          subject: _selectedSubject,
        );
      } catch (_) {}

      if (result.success) {
        // Notify admin about the new wallet request
        DioClient.sendAdminNotification(
          title: 'Wallet Request',
          body: '${appState.studentName} submitted a wallet top-up request for $_selectedSubject ($amount EGP)',
        );

        ResponseSheet.show(
          context: context,
          isSuccess: true,
          title: 'Wallet Top-up Submitted',
          message: 'Your wallet top-up request for $_selectedSubject ($amount EGP) has been submitted successfully.',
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
      } else {
        ResponseSheet.show(
          context: context,
          isSuccess: false,
          title: 'Request Failed',
          message: result.message ?? 'Request failed',
        );
      }
    } catch (e) {
      if (mounted) {
        ResponseSheet.show(
          context: context,
          isSuccess: false,
          title: 'Error',
          message: 'An error occurred. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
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
          title: const Text('Wallet Top-up'),
          centerTitle: true,
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildStepperIndicator(),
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
        ),
      ),
    );
  }

  Widget _buildStepperIndicator() {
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
        children: List.generate(_stepLabels.length * 2 - 1, (i) {
          if (i.isOdd) {
            final stepBefore = i ~/ 2;
            return Expanded(
              child: Container(
                height: 2,
                color: stepBefore < _currentStep
                    ? AppColors.accent
                    : AppColors.divider,
              ),
            );
          }
          final stepIndex = i ~/ 2;
          final isCompleted = stepIndex < _currentStep;
          final isCurrent = stepIndex == _currentStep;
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
                _stepLabels[stepIndex],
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
      child: Row(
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
                    label: 'Submit',
                    onPressed: _submit,
                    isLoading: _isLoading,
                  ),
          ),
        ],
      ),
      ),
    );
  }

  void _onNextStep() {
    if (_currentStep == 0) {
      // Ensure a class is selected
      if (_selectedClassId == 0) {
        _showSnackBar('Please select a class');
        return;
      }
      if (_screenshotImage == null) {
        _showSnackBar('Please upload a transaction screenshot');
        return;
      }
      final status = _statusCtrl.text.trim();
      if (status == 'Not Found') {
        _showSnackBar('Invalid Image');
        return;
      }
    }
    setState(() => _currentStep++);
  }

  // --- Step 1: Payment (InstaPay + Upload + OCR) ---
  Widget _buildStep1Payment() {
    return SingleChildScrollView(
      key: const ValueKey('step1'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Registered class selector
          Text('Select Class', style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          _buildClassSelector(),
          const SizedBox(height: 16),

          // Wallet balance info for selected class
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    size: 20, color: AppColors.accent),
                const SizedBox(width: 10),
                Text('Wallet Balance: ',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary)),
                Expanded(
                  child: Text('$_walletBalance EGP',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text('InstaPay Accounts', style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          if (_loadingAccounts)
            const Center(child: CircularProgressIndicator())
          else if (_instaPayAccounts.isEmpty)
            Text('No InstaPay accounts available',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary))
          else
            ...List.generate(_instaPayAccounts.length, (i) {
              final account = _instaPayAccounts[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InstapayAccountTile(account: account),
              ).animate().fadeIn(delay: Duration(milliseconds: 100 * i));
            }),

          const SizedBox(height: 24),

          Text('Upload Payment Screenshot', style: AppTextStyles.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Fields below will be auto-filled from the screenshot',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),

          GestureDetector(
            onTap: _parsingImage ? null : _pickAndParseImage,
            child: Container(
              width: double.infinity,
              height: _screenshotImage != null ? 180 : 100,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: _screenshotImage != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(_screenshotImage!, fit: BoxFit.cover),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.photo_library_outlined,
                            size: 32,
                            color: AppColors.primary.withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        Text('Tap to select from gallery',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
            ),
          ),

          if (_parsingImage)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 8),
                  Text('Analyzing receipt...',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),

          const SizedBox(height: 20),

          Text('OCR Results', style: AppTextStyles.titleMedium),
          const SizedBox(height: 12),
          AppTextField(
            controller: _totalAmountCtrl,
            label: 'Total Amount',
            readOnly: true,
            prefixIcon: const Icon(Icons.payments_outlined),
            textColor: _ocrFieldColor(_totalAmountCtrl.text, successWhen: (v) => v != 'Not Found' && v != '0' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_totalAmountCtrl.text, successWhen: (v) => v != 'Not Found' && v != '0' && v != 'No Image Uploaded'),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _transactionDateCtrl,
            label: 'Transaction Date',
            readOnly: true,
            prefixIcon: const Icon(Icons.calendar_today_outlined),
            textColor: _ocrFieldColor(_transactionDateCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_transactionDateCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _referenceCtrl,
            label: 'Reference Number',
            readOnly: true,
            prefixIcon: const Icon(Icons.tag),
            textColor: _ocrFieldColor(_referenceCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
            borderColor: _ocrFieldColor(_referenceCtrl.text, successWhen: (v) => v != 'Not Found' && v != 'No Image Uploaded'),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _statusCtrl,
            label: 'Status',
            readOnly: true,
            prefixIcon: const Icon(Icons.info_outline),
            textColor: _ocrFieldColor(_statusCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
            borderColor: _ocrFieldColor(_statusCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _ogsAccountCtrl,
            label: 'OGS Account',
            readOnly: true,
            prefixIcon: const Icon(Icons.account_circle_outlined),
            textColor: _ocrFieldColor(_ogsAccountCtrl.text, successWhen: (v) => v == 'Exist'),
            borderColor: _ocrFieldColor(_ogsAccountCtrl.text, successWhen: (v) => v == 'Exist'),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _transactionApprovedCtrl,
            label: 'Transaction Approved',
            readOnly: true,
            prefixIcon: const Icon(Icons.verified_outlined),
            textColor: _ocrFieldColor(_transactionApprovedCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
            borderColor: _ocrFieldColor(_transactionApprovedCtrl.text, successWhen: (v) => v == 'Transaction Approved'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// Registered class selector dropdown
  Widget _buildClassSelector() {
    if (_loadingClasses) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
        ),
        child: Row(
          children: [
            Icon(Icons.school_outlined,
                size: 20, color: AppColors.primary.withValues(alpha: 0.5)),
            const SizedBox(width: 12),
            Text('Loading classes...',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    if (_registeredClasses.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.school_rounded, size: 22, color: AppColors.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedSubject.isNotEmpty ? _selectedSubject : 'No session classes',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_selectedDrName.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(_selectedDrName,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        )),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Find currently selected class
    final selectedClass = _registeredClasses.cast<ClassModel?>().firstWhere(
      (c) => c!.classId == _selectedClassId,
      orElse: () => null,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.school_outlined, size: 20, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: selectedClass != null ? _selectedClassId : null,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.accent),
                hint: Text(
                  'Select Class',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                ),
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                items: _registeredClasses.map((cls) {
                  final label = cls.effectiveDisplayName.isNotEmpty
                      ? cls.effectiveDisplayName
                      : 'Class ${cls.classId}';
                  return DropdownMenuItem<int>(
                    value: cls.classId,
                    child: Text(
                      '$label — ${cls.drName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (classId) {
                  if (classId == null) return;
                  final cls = _registeredClasses
                      .firstWhere((c) => c.classId == classId);
                  _onClassSelected(cls);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Step 2: Details (Notes) ---
  Widget _buildStep2Details() {
    return SingleChildScrollView(
      key: const ValueKey('step2'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Additional Details', style: AppTextStyles.titleLarge),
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
    return SingleChildScrollView(
      key: const ValueKey('step3'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review & Confirm', style: AppTextStyles.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Please review all details before submitting your request.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),

          _summaryCard(
            title: 'Class Information',
            icon: Icons.school_outlined,
            items: [
              _summaryRow('Subject', _selectedSubject),
              _summaryRow('Dr.', _selectedDrName),
            ],
          ),
          const SizedBox(height: 12),

          _buildPriceBreakdownCard(),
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

  Widget _buildPriceBreakdownCard() {
    final isWallet = widget.paymentType.toLowerCase() == 'session';
    final paidAmount = int.tryParse(_totalAmountCtrl.text.trim()) ?? 0;

    final List<Widget> rows;
    if (isWallet) {
      // Wallet top-up flow:
      //   1) Money in: Wallet Balance + Total Paid → Wallet After (top-up)
      //   2) Money out (when attendance is taken later): Wallet After
      //      − Session Price → Wallet After Attendance
      final walletAfter = _walletBalance + paidAmount;
      final walletAfterAttendance = walletAfter - _classFees;
      rows = [
        _breakdownRow('Wallet Balance', 'EGP $_walletBalance'),
        _breakdownRow('Total Paid', 'EGP $paidAmount'),
        _breakdownRow(
          'Wallet After',
          'EGP $walletAfter',
          bold: true,
          valueColor: AppColors.success,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: AppColors.divider),
        ),
        _breakdownRow('Session Price', 'EGP $_classFees'),
        _breakdownRow(
          'Wallet After Taking Attendance',
          'EGP $walletAfterAttendance',
          bold: true,
          valueColor: walletAfterAttendance < 0
              ? AppColors.error
              : AppColors.success,
        ),
      ];
    } else {
      // Class payment: track outstanding class fees.
      final remainingBefore =
          _remaining > 0 ? _remaining : (_classFees - _totalPaid);
      final remainingAfter = remainingBefore - paidAmount;
      rows = [
        _breakdownRow('Total Class Fees', 'EGP $_classFees'),
        _breakdownRow('Total Paid Before', 'EGP $_totalPaid'),
        _breakdownRow('Remaining', 'EGP $remainingBefore'),
        if (_refundAmount > 0)
          _breakdownRow('Refund', 'EGP $_refundAmount'),
        _breakdownRow('Money Paid', 'EGP $paidAmount'),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: AppColors.divider),
        ),
        _breakdownRow(
          'Remaining After',
          'EGP $remainingAfter',
          bold: true,
          valueColor:
              remainingAfter > 0 ? AppColors.error : AppColors.success,
        ),
      ];
    }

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
              const Icon(Icons.receipt_long_outlined,
                  size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Text('Price Breakdown', style: AppTextStyles.titleMedium),
            ],
          ),
          const SizedBox(height: 12),
          ...rows,
        ],
      ),
    );
  }

  Widget _breakdownRow(String label, String value, {bool bold = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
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
}
