import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/network/dio_client.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/models/instapay_account_model.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/instapay_account_tile.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../../shared/widgets/response_sheet.dart';
import '../../classes/data/classes_repository.dart';
import '../data/attendance_repository.dart';

/// Attendance Request screen — single-page form with OCR, per PRD.
/// 6 read-only OCR fields, class group from API, gallery-only picker,
/// 6-step validation.
class AttendanceRequestScreen extends ConsumerStatefulWidget {
  final int classId;
  final String subject;
  final int studentId;
  final String drName;
  final int wallet;
  final String paymentType;
  final dynamic classFees;
  final int noGroups;
  final String? classGroup;
  /// Backend-assigned class group for this appointment — cannot be changed by user.
  final String? appointmentClassGroup;
  final int? appointmentGroupId;
  final int? tempSessionPrice;
  final int? appointmentId;
  final String? startTime;
  final String? endTime;
  final String? appointmentRoom;
  final int totalPaid;
  final int remaining;
  final int refundAmount;
  /// Raw total class fees (for "class" payment type — total course cost).
  final int classFeeTotal;

  const AttendanceRequestScreen({
    super.key,
    required this.classId,
    required this.subject,
    required this.studentId,
    required this.drName,
    required this.wallet,
    required this.paymentType,
    this.classFees,
    this.noGroups = 1,
    this.classGroup,
    this.appointmentClassGroup,
    this.appointmentGroupId,
    this.tempSessionPrice,
    this.totalPaid = 0,
    this.remaining = 0,
    this.refundAmount = 0,
    this.classFeeTotal = 0,
    this.appointmentId,
    this.startTime,
    this.endTime,
    this.appointmentRoom,
  });

  @override
  ConsumerState<AttendanceRequestScreen> createState() =>
      _AttendanceRequestScreenState();
}

class _AttendanceRequestScreenState
    extends ConsumerState<AttendanceRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Stepper
  int _currentStep = 0;
  static const _stepLabels = ['Payment', 'Details', 'Summary'];

  // InstaPay accounts
  List<InstaPayAccountModel> _instaPayAccounts = [];
  bool _loadingAccounts = true;

  // Image & OCR
  File? _screenshotImage;
  bool _parsingImage = false;

  /// Whether user chose "Continue Without Payment" for class/course type.
  bool _courseNoPayment = false;

  // 6 OCR read-only controllers
  final _totalAmountCtrl = TextEditingController();
  final _transactionDateCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _statusCtrl = TextEditingController();
  final _ogsAccountCtrl = TextEditingController();
  final _transactionApprovedCtrl = TextEditingController();

  // Editable
  final _notesController = TextEditingController();
  final _sessionPriceController = TextEditingController();

  // Class group from API
  List<String> _classGroups = [];
  String? _selectedGroup;
  bool _loadingGroups = false;

  /// Whether tempSessionPrice is a genuine discount (lower than original class fees).
  bool get _isActualDiscount {
    if (widget.tempSessionPrice == null) return false;
    final fees = (widget.classFees is num)
        ? (widget.classFees as num).toInt()
        : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;
    return fees > widget.tempSessionPrice!;
  }

  int get _originalFeesInt => (widget.classFees is num)
      ? (widget.classFees as num).toInt()
      : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;

  /// Effective session price for "session" type: tempSessionPrice (if set) or classFees.
  int get _effectiveSessionPrice =>
      widget.tempSessionPrice ?? _originalFeesInt;

  /// Whether wallet balance covers the session price (session type only).
  bool get _walletCoversSession =>
      !_isClassType && _effectiveSessionPrice > 0 && widget.wallet >= _effectiveSessionPrice;

  /// Whether this is a "class" (course) payment type.
  bool get _isClassType => widget.paymentType.toLowerCase() == 'class';

  /// Total course fee (for class type); uses classFeeTotal, fallback to classFees.
  int get _courseTotalFees =>
      widget.classFeeTotal > 0 ? widget.classFeeTotal : _originalFeesInt;

  /// Remaining = backend-computed remaining, fallback to total course fee - total paid.
  int get _courseRemaining =>
      widget.remaining > 0 ? widget.remaining : _courseTotalFees - widget.totalPaid;

  /// Whether the student has paid at least 20% of course fee,
  /// including the current InstaPay payment amount (if any).
  bool get _courseHas20Percent {
    if (_courseTotalFees <= 0) return true;
    final currentPayment = int.tryParse(_totalAmountCtrl.text.trim()) ?? 0;
    return (widget.totalPaid + currentPayment) >= (_courseTotalFees * 0.2);
  }

  /// Returns green if [successWhen] is true, red if value is non-default but
  /// fails the check, or null for default/empty values.
  Color? _ocrFieldColor(String value, {required bool Function(String) successWhen}) {
    if (value.isEmpty || value == 'No Image Uploaded' || value == '0') return null;
    return successWhen(value) ? AppColors.success : AppColors.error;
  }

  @override
  void initState() {
    super.initState();
    // Pre-fill session price from class fees per PRD
    final fees = (widget.classFees is num)
        ? (widget.classFees as num).toInt()
        : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;
    _sessionPriceController.text = fees > 0 ? '$fees' : '';
    _loadInstaPayAccounts();
    _loadClassGroups();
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

  Future<void> _loadClassGroups() async {
    // If backend provides the appointment class group, use it directly (user cannot change)
    if (widget.appointmentClassGroup != null && widget.appointmentClassGroup!.isNotEmpty) {
      setState(() {
        _classGroups = [widget.appointmentClassGroup!];
        _selectedGroup = widget.appointmentClassGroup;
        _loadingGroups = false;
      });
      return;
    }
    setState(() => _loadingGroups = true);
    try {
      final repo = ref.read(classesRepositoryProvider);
      final result = await repo.getClassGroupStudent(
        studentId: widget.studentId,
        classId: widget.classId,
      );
      if (mounted) {
        final groups = result.data ?? [];
        setState(() {
          _classGroups = groups;
          // Pre-select group passed from navigation, or first group
          if (widget.classGroup != null && groups.contains(widget.classGroup)) {
            _selectedGroup = widget.classGroup;
          } else if (groups.length == 1) {
            _selectedGroup = groups.first;
          }
          _loadingGroups = false;
        });
      }
    } catch (_) {
      if (mounted) {
        // Fallback to generated groups
        final fallback =
            List.generate(widget.noGroups > 0 ? widget.noGroups : 1, (i) => 'Group ${i + 1}');
        setState(() {
          _classGroups = fallback;
          if (widget.classGroup != null && fallback.contains(widget.classGroup)) {
            _selectedGroup = widget.classGroup;
          } else if (fallback.length == 1) {
            _selectedGroup = fallback.first;
          }
          _loadingGroups = false;
        });
      }
    }
  }

  Future<void> _pickAndParseImage() async {
    final picker = ImagePicker();
    // Gallery only per PRD — compress to avoid upload timeouts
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
        classId: widget.classId,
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
            _ogsAccountCtrl.text =
                data['ogs_account_found']?.toString() ?? '';
            _transactionApprovedCtrl.text =
                data['transaction_approved']?.toString() ?? '';
          });
        }
      } else if (mounted) {
        _resetOcrFields();
        _showSnackBar('Kindly upload clear image');
      }
    } catch (e) {
      debugPrint('[AttendanceRequest] parseImage error: $e');
      if (mounted) {
        _resetOcrFields();
        _showSnackBar('Kindly upload clear image');
      }
    } finally {
      if (mounted) setState(() => _parsingImage = false);
    }
  }

  /// PRD 6-step validation
  Future<void> _submit() async {
    // Step 1: formKey validate
    if (!_formKey.currentState!.validate()) return;

    final status = _statusCtrl.text.trim();
    final amount = _totalAmountCtrl.text.trim();
    final transDate = _transactionDateCtrl.text.trim();
    final transRef = _referenceCtrl.text.trim();
    final ogsAccount = _ogsAccountCtrl.text.trim();

    final fees = _effectiveSessionPrice.toDouble();
    final parsedAmount = double.tryParse(amount) ?? 0;
    bool noImageClassFlag = false;

    // Step 2: status == "Not Found" OR amount == "Not Found"
    if (status == 'Not Found' || amount == 'Not Found') {
      _showSnackBar('Invalid Image');
      return;
    }

    // Step 3: amount == "0" AND status == "No Image Uploaded"
    if ((amount == '0' || amount.isEmpty) &&
        (status == 'No Image Uploaded' || status.isEmpty)) {
      // For "class" (course) type: enforce 20% minimum payment rule
      if (_isClassType) {
        if (!_courseHas20Percent) {
          _showSnackBar(
            'Minimum 20% of course fee must be paid. Please visit reception.',
          );
          return;
        }
      } else {
        // Session type: check wallet balance vs effective session price
        if (!_walletCoversSession) {
          _showSnackBar('Insufficient wallet balance');
          return;
        }
      }
      // Show confirm dialog
      final proceed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Confirm'),
          content: Text(
            _isClassType
                ? 'Confirm attendance without additional payment?'
                : 'Your wallet balance (EGP ${widget.wallet}) covers the session price (EGP $_effectiveSessionPrice). Confirm attendance using wallet balance?',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm')),
          ],
        ),
      );
      if (proceed != true) return;
      noImageClassFlag = true;
    } else {
      // Step 4: has image — check wallet + amount >= session price (session type)
      if (widget.paymentType == 'session' &&
          fees > 0 &&
          (widget.wallet + parsedAmount) < fees) {
        _showSnackBar('Balance + paid amount is less than session price');
        return;
      }
    }

    // Step 5: if not noImageClassFlag, check all OCR fields
    if (!noImageClassFlag) {
      if (amount == '0' || amount.isEmpty ||
          status == 'No Image Uploaded' || status.isEmpty ||
          status != 'Transaction Approved' ||
          transRef == 'Not Found' || transRef.isEmpty ||
          transDate == 'Not Found' || transDate.isEmpty) {
        _showSnackBar('Something is missing in InstaPay Image');
        return;
      }
      // Step 6: check ogs_account == "Exist"
      if (ogsAccount != 'Exist') {
        _showSnackBar('InstaPay account not linked to OGS HUB');
        return;
      }
    }

    // All validations passed — check for duplicate attendance before submitting
    setState(() => _isLoading = true);
    try {
      // --- Duplicate check ---
      // 1. Check pending / in-review requests for this class
      final attendanceRepo = ref.read(attendanceRepositoryProvider);
      final classesRepo = ref.read(classesRepositoryProvider);
      final requestResult = await attendanceRepo.getAttendanceRequestData(
        studentId: widget.studentId,
        classId: widget.classId,
      );
      if (requestResult.success && requestResult.data != null) {
        for (final req in requestResult.data!) {
          final displayName = req['display_name']?.toString() ?? '';
          final classIdResp = req['class_id']?.toString();
          final classGroupResp = req['class_group']?.toString() ?? '';
          final status = (req['request_status']?.toString() ?? '').toLowerCase();

          // Match by class_id (if returned) or display_name
          final classMatches = (classIdResp != null && classIdResp == widget.classId.toString())
              || displayName.toLowerCase() == widget.subject.toLowerCase();

          // Match by group only when the response includes that field
          final groupMatches = classGroupResp.isEmpty
              || classGroupResp.toLowerCase() == (_selectedGroup ?? '').toLowerCase();

          if (classMatches && groupMatches) {
            if (status.contains('pending')) {
              if (mounted) setState(() => _isLoading = false);
              _showSnackBar(
                'You already have a pending attendance request for this class'
                '${classGroupResp.isNotEmpty ? ' (${classGroupResp})' : ''}.',
              );
              return;
            }
            if (status == 'approved' ||
                status == 'accepted' ||
                status == 'confirmed' ||
                status.contains('confirmation')) {
              if (mounted) setState(() => _isLoading = false);
              _showSnackBar(
                'Your attendance request for this class'
                '${classGroupResp.isNotEmpty ? ' (${classGroupResp})' : ''} '
                'has already been approved.',
              );
              return;
            }
          }
        }
      }

      // 2. Check confirmed attendance history for the same class + group
      //    ONLY for today's date — past attendance for the same group must
      //    not block a new session on a different day.
      final historyResult = await classesRepo.getAttendanceHistory(
        studentId: widget.studentId,
        classId: widget.classId,
      );
      if (historyResult.success && historyResult.data != null) {
        final now = DateTime.now();
        for (final record in historyResult.data!) {
          final recordGroup = record['class_group']?.toString() ?? '';
          if (recordGroup.isEmpty ||
              recordGroup.toLowerCase() != (_selectedGroup ?? '').toLowerCase()) {
            continue;
          }
          final rawDate = (record['added_date2'] ??
                  record['date'] ??
                  record['added_date'] ??
                  '')
              .toString()
              .trim();
          final recordDate = _parseHistoryDate(rawDate);
          if (recordDate == null) continue;
          final sameDay = recordDate.year == now.year &&
              recordDate.month == now.month &&
              recordDate.day == now.day;
          if (sameDay) {
            if (mounted) setState(() => _isLoading = false);
            _showSnackBar(
              'You already have confirmed attendance for this class and group ($_selectedGroup) today.',
            );
            return;
          }
        }
      }
      // --- End duplicate check ---
    } catch (_) {
      // Do not block submission if duplicate check fails
    }

    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final sessionPrice = _sessionPriceController.text.trim();
      final result = await repo.requestAttendance(
        classId: widget.classId,
        studentId: widget.studentId,
        moneyPaid: amount.isEmpty ? '0' : amount,
        classGroup: _selectedGroup ?? '',
        notes: _notesController.text.trim(),
        sessionPrice: sessionPrice.isEmpty ? '0' : sessionPrice,
        transactionStatus: noImageClassFlag ? '' : 'instapay',
        transactionDate: noImageClassFlag ? '' : _formatTransactionDate(transDate),
        transactionReference: noImageClassFlag ? '' : transRef,
        instaPayImage: noImageClassFlag ? null : _screenshotImage,
      );

      if (!mounted) return;

      // Record activity
      final appState = ref.read(appStateProvider);
      try {
        await FirestoreCollections.recordActivity(
          studentId: appState.studentID,
          studentName: appState.studentName,
          studentMobile: appState.studentMobile,
          activity: AppConstants.activityRequestAttendance,
          classId: widget.classId,
          subject: widget.subject,
        );
      } catch (_) {}

      if (result.success) {
        // Notify admin about the new attendance request
        DioClient.sendAdminNotification(
          title: 'Attendance Request',
          body: '${appState.studentName} submitted an attendance request for ${widget.subject}',
        );

        if (mounted) {
          context.go(
            RouteNames.attendanceSuccess,
            extra: {
              'subject': widget.subject,
              'message': result.data?['reason']?.toString(),
            },
          );
        }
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

  /// Parse an attendance-history date string into a [DateTime].
  ///
  /// The backend has historically used several formats for this field
  /// (`added_date2`, `date`, `added_date`), so try the known formats and fall
  /// back to [DateTime.tryParse] for ISO-like strings. Returns `null` when the
  /// value can't be parsed.
  DateTime? _parseHistoryDate(String raw) {
    if (raw.isEmpty) return null;
    const formats = <String>[
      'MMM d, yyyy',        // "Feb 24, 2025"
      'MMM dd, yyyy',       // "Feb 04, 2025"
      'd MMM yyyy',         // "24 Feb 2025"
      'dd MMM yyyy',        // "04 Feb 2025"
      'dd/MM/yyyy',         // "24/02/2025"
      'yyyy-MM-dd',         // "2025-02-24"
      'yyyy-MM-dd HH:mm',   // "2025-02-24 13:05"
      'dd MMM yyyy hh:mm a',// "24 Feb 2025 01:05 PM"
    ];
    for (final f in formats) {
      try {
        return DateFormat(f).parseStrict(raw);
      } catch (_) {/* try next */}
    }
    return DateTime.tryParse(raw);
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
    _sessionPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Request Attendance'),
          centerTitle: true,
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              // Stepper indicator
              _buildStepperIndicator(),
              // Step content
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: _buildStepContent(),
                ),
              ),
              // Navigation buttons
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
            // Connector line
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
                    label: 'Submit Attendance',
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
      // Validate step 1: Check if OCR has been attempted or wallet-only flow
      final status = _statusCtrl.text.trim();

      if (status == 'Not Found') {
        _showSnackBar('Invalid Image');
        return;
      }

      // Class/course type: "Continue Without Payment" skips image check
      if (_isClassType) {
        if (!_courseHas20Percent) {
          _showSnackBar(
            'Minimum 20% of course fee must be paid. Please visit reception.',
          );
          return;
        }
        // If user chose no-payment path, skip image validation
        if (_courseNoPayment) {
          // OK to proceed
        } else if (_screenshotImage == null) {
          _showSnackBar('Please upload a payment screenshot');
          return;
        }
      } else if (_screenshotImage == null) {
        // Session type: allow wallet-only flow when balance covers session price
        if (!_walletCoversSession) {
          _showSnackBar('Please upload a payment screenshot');
          return;
        }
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
          // Subject + DR header card
          if (widget.subject.isNotEmpty)
            Container(
              width: double.infinity,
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
                        Text(widget.subject,
                            style: AppTextStyles.titleMedium.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        if (widget.drName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(widget.drName,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),

          // --- Course info card for "class" type ---
          if (_isClassType) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.school_outlined, size: 18, color: AppColors.accent),
                      const SizedBox(width: 8),
                      Text('Course Payment Summary', style: AppTextStyles.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _breakdownRow('Total Course Fee', 'EGP $_courseTotalFees'),
                  _breakdownRow('Total Paid', 'EGP ${widget.totalPaid}'),
                  if (widget.refundAmount > 0)
                    _breakdownRow('Refund', 'EGP ${widget.refundAmount}'),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  _breakdownRow(
                    'Remaining',
                    'EGP $_courseRemaining',
                    bold: true,
                    valueColor: _courseRemaining <= 0 ? AppColors.success : AppColors.error,
                  ),
                  if (!_courseHas20Percent) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, size: 20, color: AppColors.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Minimum 20% of course fee (EGP ${(_courseTotalFees * 0.2).toInt()}) must be paid. Please visit reception.',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Payment choice for course type (only if 20% is met)
            if (_courseHas20Percent) ...[
              Text('Payment Option', style: AppTextStyles.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _courseNoPayment = true;
                        _screenshotImage = null;
                        _resetOcrFields();
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                        decoration: BoxDecoration(
                          color: _courseNoPayment
                              ? AppColors.accent.withValues(alpha: 0.12)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _courseNoPayment
                                ? AppColors.accent
                                : AppColors.divider,
                            width: _courseNoPayment ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 28,
                              color: _courseNoPayment
                                  ? AppColors.accent
                                  : AppColors.textHint,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Continue Without\nPayment',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: _courseNoPayment
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _courseNoPayment
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _courseNoPayment = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                        decoration: BoxDecoration(
                          color: !_courseNoPayment
                              ? AppColors.primary.withValues(alpha: 0.08)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: !_courseNoPayment
                                ? AppColors.primary
                                : AppColors.divider,
                            width: !_courseNoPayment ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.payment_outlined,
                              size: 28,
                              color: !_courseNoPayment
                                  ? AppColors.primary
                                  : AppColors.textHint,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add Payment',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: !_courseNoPayment
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: !_courseNoPayment
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ],

          // --- Wallet covers session price notification ---
          if (_walletCoversSession) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded,
                        size: 20, color: AppColors.success),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Wallet Balance Covers Session',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your wallet (EGP ${widget.wallet}) covers the session price (EGP $_effectiveSessionPrice). You can proceed without uploading an InstaPay receipt.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.success.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // --- Session price info card for "session" type ---
          if (!_isClassType) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _isActualDiscount
                    ? AppColors.success.withValues(alpha: 0.08)
                    : AppColors.accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isActualDiscount
                      ? AppColors.success.withValues(alpha: 0.2)
                      : AppColors.accent.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.payments_outlined,
                    size: 20,
                    color: _isActualDiscount
                        ? AppColors.success
                        : AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Session Price: ',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_isActualDiscount) ...[
                    Text(
                      'EGP $_originalFeesInt',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        decoration: TextDecoration.lineThrough,
                        decorationColor: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'EGP ${widget.tempSessionPrice}',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ] else
                    Text(
                      'EGP ${widget.tempSessionPrice ?? _originalFeesInt}',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // InstaPay section — hidden for class type when "Continue Without Payment" is selected
          if (!(_isClassType && _courseNoPayment)) ...[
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

          // Upload screenshot (gallery only)
          Text('Upload Payment Screenshot', style: AppTextStyles.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Select an InstaPay payment screenshot from gallery',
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

          // 6 read-only OCR fields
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
          ], // end of if (!(_isClassType && _courseNoPayment))
        ],
      ),
    );
  }

  // --- Step 2: Details (Session Price + Class Group + Notes) ---
  Widget _buildStep2Details() {
    final bool groupIsFixed = widget.appointmentClassGroup != null &&
        widget.appointmentClassGroup!.isNotEmpty;
    return SingleChildScrollView(
      key: const ValueKey('step2'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Additional Details', style: AppTextStyles.titleLarge),
          const SizedBox(height: 16),

          // Price (read-only, from class fees or temp_session_price)
          AppTextField(
            controller: _sessionPriceController,
            label: _isClassType ? 'Course Fee (EGP)' : 'Session Price (EGP)',
            hint: '0',
            keyboardType: TextInputType.number,
            readOnly: true,
            prefixIcon: const Icon(Icons.price_check_outlined),
          ),

          // Class group — read-only when backend provides appointment_class_group
          const SizedBox(height: 16),
          if (_loadingGroups)
            const Center(child: CircularProgressIndicator())
          else if (groupIsFixed)
            // Backend-assigned group: display as read-only text field
            AppTextField(
              controller: TextEditingController(text: _selectedGroup ?? ''),
              label: 'Class Group',
              readOnly: true,
              prefixIcon: const Icon(Icons.group_outlined),
            )
          else if (_classGroups.isNotEmpty)
            DropdownButtonFormField<String>(
              value: _selectedGroup,
              decoration: InputDecoration(
                labelText: 'Class Group',
                hintText: 'Select group',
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
                  borderSide: const BorderSide(
                      color: AppColors.primary, width: 1.5),
                ),
              ),
              items: _classGroups
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedGroup = val),
            ),

          const SizedBox(height: 16),

          // Notes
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

  // --- Step 3: Summary (review before submit) ---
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

          // Class info card
          _summaryCard(
            title: 'Class Information',
            icon: Icons.school_outlined,
            items: [
              _summaryRow('Subject', widget.subject),
              _summaryRow('Dr.', widget.drName),
              if (_selectedGroup != null)
                _summaryRow('Group', _selectedGroup!),
            ],
          ),
          const SizedBox(height: 12),

          // Price breakdown card
          _buildPriceBreakdownCard(),
          const SizedBox(height: 12),

          // Payment info card
          if (_screenshotImage != null && !(_isClassType && _courseNoPayment)) ...[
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
          ],

          // Additional details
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
    final effectivePrice = widget.tempSessionPrice ?? _originalFeesInt;
    final wallet = widget.wallet;
    final parsedAmount = int.tryParse(_totalAmountCtrl.text.trim()) ?? 0;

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
              const Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Text('Price Breakdown', style: AppTextStyles.titleMedium),
            ],
          ),
          const SizedBox(height: 12),
          if (_isClassType) ...[
            // Course type breakdown
            _breakdownRow('Total Course Fee', 'EGP $_courseTotalFees'),
            _breakdownRow('Total Paid', 'EGP ${widget.totalPaid}'),
            if (widget.refundAmount > 0)
              _breakdownRow('Refund', 'EGP ${widget.refundAmount}'),
            if (parsedAmount > 0)
              _breakdownRow('This Payment', 'EGP $parsedAmount'),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.divider),
            ),
            _breakdownRow(
              'Remaining',
              'EGP ${_courseRemaining - parsedAmount}',
              bold: true,
              valueColor: (_courseRemaining - parsedAmount) <= 0
                  ? AppColors.success
                  : AppColors.error,
            ),
          ] else ...[
            // Session type breakdown
            _breakdownRow('Amount Paid', 'EGP $parsedAmount'),
            _breakdownRow('Session Price', 'EGP $effectivePrice'),
            _breakdownRow('Current Wallet Balance', 'EGP $wallet'),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.divider),
            ),
            _breakdownRow(
              'Wallet After Payment',
              'EGP ${parsedAmount - effectivePrice + wallet}',
              bold: true,
              valueColor: (parsedAmount - effectivePrice + wallet) >= 0
                  ? AppColors.success
                  : AppColors.error,
            ),
          ],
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