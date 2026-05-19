import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/celebration_overlay.dart';
import '../data/classes_repository.dart';

/// Universal receipt screen — fetches receipt data from API by type + id.
/// Supports receipt_type: attendance_request, attendance, wallet.
class UniversalReceiptScreen extends ConsumerStatefulWidget {
  final String receiptType;
  final int recordId;

  const UniversalReceiptScreen({
    super.key,
    required this.receiptType,
    required this.recordId,
  });

  @override
  ConsumerState<UniversalReceiptScreen> createState() =>
      _UniversalReceiptScreenState();
}

class _UniversalReceiptScreenState
    extends ConsumerState<UniversalReceiptScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  final _screenshotController = ScreenshotController();

  // ── Confirmation listening (for attendance_request with pending confirmation) ──
  bool _confirmed = false;
  bool _showCelebration = false;
  StreamSubscription<RemoteMessage>? _fcmSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSub;
  Set<String>? _seenDocIds;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchReceipt();
  }

  Future<void> _fetchReceipt() async {
    final repo = ref.read(classesRepositoryProvider);
    final result = await repo.getUniversalReceipt(
      receiptType: widget.receiptType,
      recordId: widget.recordId,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.success && result.data != null) {
        _data = result.data;
      } else {
        _error = result.message ?? 'Failed to load receipt';
      }
    });

    // Start listening for confirmation if this is an attendance_request
    // that's not yet finalised (pending OR pending confirmation).
    // NOTE: Do NOT auto-celebrate when opening an already-confirmed receipt;
    // the celebration is reserved for the moment a real-time confirmation
    // arrives while this screen is open.
    if (_data != null && widget.receiptType == 'attendance_request') {
      final status = (_data?['status'] ?? '').toString().toLowerCase();
      final isFinal = status == 'rejected' ||
          status == 'approved - attendance deleted' ||
          status == 'cancelled' ||
          status == 'canceled' ||
          status == 'confirmed' ||
          status == 'accepted' ||
          status == 'approved';
      if (!isFinal) {
        _startConfirmationListeners();
        _startStatusPolling();
      }
    }
  }

  /// Periodically re-fetch the receipt to detect status flip even if FCM/Firestore
  /// notification was missed (network glitch, foreground FCM delivery, etc.).
  void _startStatusPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted || _confirmed) {
        _pollTimer?.cancel();
        return;
      }
      try {
        final repo = ref.read(classesRepositoryProvider);
        final result = await repo.getUniversalReceipt(
          receiptType: widget.receiptType,
          recordId: widget.recordId,
        );
        if (!mounted || _confirmed) return;
        if (result.success && result.data != null) {
          final newStatus = (result.data?['status'] ?? '').toString().toLowerCase();
          if (newStatus == 'confirmed' ||
              newStatus == 'accepted' ||
              newStatus == 'approved') {
            setState(() => _data = result.data);
            _triggerConfirmation();
          }
        }
      } catch (_) {}
    });
  }

  /// Start listening for attendance confirmation via FCM and Firestore
  void _startConfirmationListeners() {
    final studentId = ref.read(appStateProvider).studentID;

    // FCM listener
    _fcmSub = FirebaseMessaging.onMessage.listen((message) {
      if (!mounted || _confirmed) return;
      final data = message.data;
      final notification = message.notification;
      final isConfirmation =
          data['type'] == 'attendance_confirmed' ||
          (notification?.title?.toLowerCase().contains('confirmed') ?? false) ||
          (notification?.body?.toLowerCase().contains('confirmed') ?? false);
      if (isConfirmation) _triggerConfirmation();
    });

    // Firestore listener
    _firestoreSub = FirestoreCollections.notificationsStream(
      studentId,
      limit: 5,
    ).listen(
      (snapshot) {
        if (!mounted || _confirmed) return;
        final currentIds = snapshot.docs.map((d) => d.id).toSet();
        if (_seenDocIds == null) {
          _seenDocIds = currentIds;
          return;
        }
        final newDocIds = currentIds.difference(_seenDocIds!);
        _seenDocIds = currentIds;
        if (newDocIds.isEmpty) return;
        for (final doc in snapshot.docs) {
          if (!newDocIds.contains(doc.id)) continue;
          final data = doc.data();
          final content = (data['content'] ?? '').toString().toLowerCase();
          final title = (data['title'] ?? '').toString().toLowerCase();
          if (content.contains('confirmed') || title.contains('confirmed')) {
            _triggerConfirmation();
            break;
          }
        }
      },
      onError: (_) {},
    );
  }

  void _triggerConfirmation() {
    if (!mounted || _confirmed) return;
    setState(() {
      _confirmed = true;
      _showCelebration = true;
    });
  }

  void _onCelebrationComplete() {
    if (!mounted) return;
    ref.read(homeReloadProvider.notifier).state++;
    context.go(RouteNames.homePage);
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    _firestoreSub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  /// Whether this receipt is currently listening for attendance confirmation
  bool get _isPendingConfirmation {
    if (_data == null || widget.receiptType != 'attendance_request') return false;
    final status = (_data?['status'] ?? '').toString().toLowerCase();
    return status.contains('pending confirmation') && !_confirmed;
  }

  @override
  Widget build(BuildContext context) {
    final title = _data != null
        ? (_str('name_subject').isNotEmpty
            ? _str('name_subject')
            : _str('display_name').isNotEmpty
                ? _str('display_name')
                : 'Receipt')
        : 'Receipt';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _buildErrorView()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Screenshot(
                            controller: _screenshotController,
                            child: Container(
                              color: AppColors.background,
                          child: _buildReceipt(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildActionButtons(),
                      // Waiting for confirmation indicator
                      if (_isPendingConfirmation) ...[
                        const SizedBox(height: 16),
                        _buildConfirmationIndicator(),
                      ],
                      SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
                    ],
                  ),
                ),
          if (_showCelebration)
            CelebrationOverlay(
              duration: const Duration(seconds: 3),
              onComplete: _onCelebrationComplete,
            ),
        ],
      ),
    );
  }

  // ─── Share & Save ─────────────────────────────────────

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _saveReceipt,
            icon: const Icon(Icons.save_alt_rounded, size: 20),
            label: const Text('Save'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _shareReceipt,
            icon: const Icon(Icons.share_rounded, size: 20),
            label: const Text('Share'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.primary),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Indicator shown when waiting for admin to scan QR and confirm attendance
  Widget _buildConfirmationIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.warning,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Show QR to Admin — Waiting for confirmation...',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.warning),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms);
  }

  Future<Uint8List?> _captureReceipt() async {
    try {
      return await _screenshotController.capture(
        delay: const Duration(milliseconds: 50),
        pixelRatio: 3.0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareReceipt() async {
    final image = await _captureReceipt();
    if (image == null || !mounted) {
      _showSnack('Failed to capture receipt');
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/receipt_${widget.recordId}.png');
    await file.writeAsBytes(image);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Receipt',
    );
  }

  Future<void> _saveReceipt() async {
    final image = await _captureReceipt();
    if (image == null || !mounted) {
      _showSnack('Failed to capture receipt');
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/receipt_${widget.recordId}.png');
      await file.writeAsBytes(image);
      await Gal.putImage(file.path);
      if (mounted) _showSnack('Saved to gallery');
    } catch (_) {
      if (mounted) _showSnack('Failed to save to gallery');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  // ─── Helpers ───────────────────────────────────────────

  String _str(String key) => _data?[key]?.toString() ?? '';
  num _num(String key) => _data?[key] is num ? _data![key] as num : 0;

  Map<String, dynamic> _map(String key) =>
      _data?[key] is Map ? Map<String, dynamic>.from(_data![key] as Map) : {};

  Color _parseColor(String hex, Color fallback) {
    try {
      final cleaned = hex.replaceAll('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
      if (cleaned.length == 8) {
        return Color(int.parse(cleaned, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  // ─── Error View ────────────────────────────────────────

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _fetchReceipt();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Receipt Layout ────────────────────────────────────

  Widget _buildReceipt() {
    final qrData = _str('qr_data');
    final receiptId = _str('receipt_id');
    final status = _str('status');
    final statusColorHex = _str('status_color');
    final statusColor = statusColorHex.isNotEmpty
        ? _parseColor(statusColorHex, AppColors.textSecondary)
        : AppColors.textSecondary;

    // Date/time
    final requestDate = _str('request_date');
    final date = _str('date');
    final time = _str('time');

    // Choose best date to display
    String dateDisplay = '';
    if (date.isNotEmpty) {
      dateDisplay = time.isNotEmpty ? '$date  ·  $time' : date;
    } else if (requestDate.isNotEmpty) {
      dateDisplay = requestDate;
    }

    return Column(
      children: [
        // ── QR Card (top) ──
        _buildQrCard(qrData, receiptId, dateDisplay, status, statusColor),

        const SizedBox(height: 16),

        // ── Details Card ──
        _buildDetailsCard(),
      ],
    );
  }

  // ─── QR Card ───────────────────────────────────────────

  Widget _buildQrCard(
    String qrData,
    String receiptId,
    String dateDisplay,
    String status,
    Color statusColor,
  ) {
    final hasQr = qrData.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        vertical: hasQr ? 18 : 14,
        horizontal: 16,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, Color(0xFF163D6B)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Receipt type label
          _buildReceiptTypeChip(),

          // QR Code
          if (hasQr) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: BarcodeWidget(
                barcode: Barcode.qrCode(),
                data: qrData,
                width: 110,
                height: 110,
                color: AppColors.primary,
              ),
            ),
          ],

          if (receiptId.isNotEmpty) ...[
            SizedBox(height: hasQr ? 10 : 8),
            Text(
              receiptId,
              style: AppTextStyles.titleLarge.copyWith(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          // Status badge
          if (status.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                status,
                style: AppTextStyles.bodySmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],

          if (dateDisplay.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              dateDisplay,
              style: AppTextStyles.bodySmall.copyWith(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 400.ms);
  }

  // ─── Details Card ──────────────────────────────────────

  Widget _buildDetailsCard() {
    final nameSubject = _str('name_subject');
    final displayName = _str('display_name');
    final instructorName = _str('instructor_name');
    final studentName = _str('student_name');
    final currency = _str('currency').isNotEmpty ? _str('currency') : 'EGP';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Class / subject info
            if (nameSubject.isNotEmpty) ...[
              Text(
                nameSubject,
                style: AppTextStyles.titleLarge.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
            ] else if (displayName.isNotEmpty) ...[
              Text(
                displayName,
                style: AppTextStyles.titleLarge.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
            ],

            if (instructorName.isNotEmpty)
              Text(
                instructorName,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),

            if (studentName.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                studentName,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],

            if (nameSubject.isNotEmpty ||
                displayName.isNotEmpty ||
                instructorName.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
            ],

            // ── Payment section ──
            ..._buildPaymentSection(currency),

            // ── Class breakdown (fees / paid / remaining) ──
            ..._buildPriceBreakdown(currency),

            // ── Wallet info ──
            ..._buildWalletInfo(currency),

            // ── Common info rows ──
            ..._buildInfoRows(),

            // ── InstaPay proof (reference + image button) ──
            ..._buildInstapayBlock(),

            // ── Rejection reason (if rejected) ──
            ..._buildRejectionReason(),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms);
  }

  // ─── Payment Section ──────────────────────────────────

  List<Widget> _buildPaymentSection(String currency) {
    final type = _str('receipt_type');
    final widgets = <Widget>[];

    // Friendly receipt-type label (mirrors the chip in the QR card).
    String receiptTypeLabel;
    switch (type) {
      case 'attendance_request':
        receiptTypeLabel = 'Attendance Request';
      case 'attendance':
        receiptTypeLabel = 'Attendance';
      case 'wallet_request':
        receiptTypeLabel = 'Wallet Request';
      case 'payment_request':
        receiptTypeLabel = 'Payment Request';
      case 'wallet':
        final source = _str('source').toLowerCase();
        final plus = _num('plus');
        final minus = _num('minus');
        if (source.contains('attendance')) {
          receiptTypeLabel = 'Wallet · Attendance';
        } else if (plus > 0 && minus == 0) {
          receiptTypeLabel = 'Add Money';
        } else if (minus > 0 && plus == 0) {
          receiptTypeLabel = 'Wallet Deduction';
        } else {
          receiptTypeLabel = 'Wallet';
        }
      default:
        receiptTypeLabel = 'Receipt';
    }

    switch (type) {
      case 'attendance_request':
        final moneyPaid = _num('money_paid');
        final paymentMethod = _str('payment_method');
        if (moneyPaid > 0) {
          widgets.add(_detailRow('Money Paid', '$moneyPaid $currency'));
        }
        widgets.add(_detailRow(
            'Payment Method', paymentMethod.isNotEmpty ? paymentMethod : 'Cash'));
        widgets.add(_detailRow('Receipt Type', receiptTypeLabel));

      case 'attendance':
        final moneyPaidInAttendance = _num('money_paid_in_attendance');
        final originalMoneyPaid = _num('original_money_paid');
        final paymentMethod = _str('payment_method');
        if (originalMoneyPaid > 0) {
          widgets
              .add(_detailRow('Original Paid', '$originalMoneyPaid $currency'));
        }
        if (moneyPaidInAttendance > 0) {
          widgets.add(_detailRow(
              'Paid in Attendance', '$moneyPaidInAttendance $currency'));
        }
        widgets.add(_detailRow(
            'Payment Method', paymentMethod.isNotEmpty ? paymentMethod : 'Cash'));
        widgets.add(_detailRow('Receipt Type', receiptTypeLabel));

      case 'wallet':
        final plus = _num('plus');
        final minus = _num('minus');
        final balance = _num('balance');
        final source = _str('source');
        final moneyPaid = _num('money_paid');
        final totalAmountDue = _num('total_amount_due');

        if (plus > 0) {
          widgets.add(_detailRow('Added to Wallet', '+$plus $currency'));
        }
        if (minus > 0) {
          widgets.add(_detailRow('Deducted from Wallet', '-$minus $currency'));
        }
        widgets.add(_detailRow('Wallet Balance', '$balance $currency'));
        if (moneyPaid > 0) {
          widgets.add(_detailRow('Money Paid', '$moneyPaid $currency'));
        }
        if (totalAmountDue > 0) {
          widgets
              .add(_detailRow('Total Amount Due', '$totalAmountDue $currency'));
        }
        if (source.isNotEmpty) {
          widgets.add(_detailRow('Source', source));
        }
        widgets.add(_detailRow('Receipt Type', receiptTypeLabel));

      // wallet_request / payment_request: their domain-specific fields are
      // rendered by _buildInfoRows / wallet info, so here we only emit the
      // Receipt Type line so every receipt is labelled consistently.
      default:
        widgets.add(_detailRow('Receipt Type', receiptTypeLabel));
    }

    if (widgets.isNotEmpty) {
      widgets.addAll([
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 16),
      ]);
    }
    return widgets;
  }

  // ─── Class Payment Info ────────────────────────────────

  List<Widget> _buildClassPaymentInfo(String currency) {
    final info = _map('class_payment_info');
    if (info.isEmpty) return [];

    num iNum(String key) => info[key] is num ? info[key] as num : 0;

    final classFees = iNum('class_fees');
    final totalPaid = iNum('total_paid');
    final remaining = iNum('remaining');
    final refund = iNum('refund_amount');
    final thisSession = iNum('this_session_payment');

    final widgets = <Widget>[
      Text(
        'Course Payment Summary',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
      _detailRow('Course Fees', '$classFees $currency'),
      _detailRow('Total Paid', '$totalPaid $currency'),
      if (refund > 0) _detailRow('Refund', '$refund $currency'),
      if (thisSession > 0)
        _detailRow('This Session', '$thisSession $currency'),
      Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: remaining > 0
              ? AppColors.warning.withValues(alpha: 0.08)
              : AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Remaining',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: remaining > 0 ? AppColors.warning : AppColors.success,
              ),
            ),
            Text(
              '$remaining $currency',
              style: AppTextStyles.titleLarge.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: remaining > 0 ? AppColors.warning : AppColors.success,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ];
    return widgets;
  }

  // ─── Price Breakdown ──────────────────────────────────

  List<Widget> _buildPriceBreakdown(String currency) {
    final breakdown = _map('price_breakdown');
    final classPayment = _map('class_payment_info');

    num pbNum(String key) =>
        breakdown[key] is num ? breakdown[key] as num : 0;
    num cpNum(String key) =>
        classPayment[key] is num ? classPayment[key] as num : 0;

    // Determine payment type — session vs class.
    final paymentType = (_str('class_payment_type').isNotEmpty
            ? _str('class_payment_type')
            : _str('payment_type'))
        .toLowerCase();
    final isSession = paymentType == 'session';

    if (isSession) {
      return _buildSessionBreakdown(currency, pbNum);
    }
    return _buildClassBreakdown(currency, pbNum, cpNum);
  }

  List<Widget> _buildSessionBreakdown(
      String currency, num Function(String) pbNum) {
    // Session price: prefer price_breakdown.session_price,
    // fall back to top-level session_price.
    num sessionPrice = pbNum('session_price');
    if (sessionPrice <= 0) sessionPrice = _num('session_price');

    // Wallet before / after — top-level fields.
    final walletBefore = _num('wallet_balance_before');
    final walletAfter = _num('wallet_balance_after');

    // Payment amount paid in this session.
    num payment = pbNum('total_money_paid');
    if (payment <= 0) payment = _num('money_paid_in_attendance');
    if (payment <= 0) payment = _num('money_paid');

    if (sessionPrice <= 0 &&
        walletBefore <= 0 &&
        walletAfter <= 0 &&
        payment <= 0) {
      return [];
    }

    return [
      Text(
        'Session Breakdown',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
      _detailRow('Session Price', '$sessionPrice $currency'),
      _detailRow('Wallet Before', '$walletBefore $currency'),
      _detailRow('Wallet After', '$walletAfter $currency'),
      Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Payment',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            Text(
              '$payment $currency',
              style: AppTextStyles.titleLarge.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _buildClassBreakdown(String currency,
      num Function(String) pbNum, num Function(String) cpNum) {
    // ── Class Fees: prefer class_payment_info.class_fees,
    // fall back to sum of price_breakdown components.
    num classFees = cpNum('class_fees');
    if (classFees <= 0) {
      classFees = pbNum('session_total') +
          pbNum('mock_total') +
          pbNum('record_total') +
          pbNum('expenses');
    }

    // ── Total Paid: prefer class_payment_info.total_paid,
    // fall back to price_breakdown.total_money_paid then top-level.
    num totalPaid = cpNum('total_paid');
    if (totalPaid <= 0) totalPaid = pbNum('total_money_paid');
    if (totalPaid <= 0) totalPaid = _num('money_paid_in_attendance');
    if (totalPaid <= 0) totalPaid = _num('money_paid');

    // ── Remaining: prefer class_payment_info.remaining, else compute.
    num remaining = cpNum('remaining');
    if (remaining == 0 && (classFees > 0 || totalPaid > 0)) {
      remaining = classFees - totalPaid;
    }

    if (classFees <= 0 && totalPaid <= 0 && remaining == 0) {
      return [];
    }

    final remainingColor = remaining > 0
        ? AppColors.warning
        : remaining < 0
            ? AppColors.error
            : AppColors.success;

    return [
      Text(
        'Class Breakdown',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
      _detailRow('Class Fees', '$classFees $currency'),
      _detailRow('Total Paid', '$totalPaid $currency'),
      Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: remainingColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Remaining',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: remainingColor,
              ),
            ),
            Text(
              '$remaining $currency',
              style: AppTextStyles.titleLarge.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: remainingColor,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ];
  }

  // ─── Wallet Info ──────────────────────────────────────

  List<Widget> _buildWalletInfo(String currency) {
    final walletInfo = _map('wallet_info');
    if (walletInfo.isEmpty) return [];

    final widgets = <Widget>[
      Text(
        'Wallet Details',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
    ];

    num wNum(String key) =>
        walletInfo[key] is num ? walletInfo[key] as num : 0;
    String wStr(String key) => walletInfo[key]?.toString() ?? '';

    final plus = wNum('plus');
    final minus = wNum('minus');
    final balance = wNum('balance');
    final source = wStr('source');
    final rawAddedBy = wStr('added_by');
    final addedBy = rawAddedBy.toLowerCase().contains('mobileapp')
        ? ref.read(appStateProvider).studentName
        : rawAddedBy;

    if (plus > 0) widgets.add(_detailRow('Wallet Added', '+$plus $currency'));
    if (minus > 0) {
      widgets.add(_detailRow('Wallet Deducted', '-$minus $currency'));
    }
    widgets.add(_detailRow('Wallet Balance', '$balance $currency'));
    if (source.isNotEmpty) widgets.add(_detailRow('Source', source));
    if (addedBy.isNotEmpty) widgets.add(_detailRow('Wallet Added By', addedBy));

    // Wallet balance after (top-level field)
    final balanceAfter = _num('wallet_balance_after');
    if (balanceAfter > 0) {
      widgets
          .add(_detailRow('Balance After', '$balanceAfter $currency'));
    }

    widgets.addAll([
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ]);
    return widgets;
  }

  // ─── Receipt Type Chip ────────────────────────────────

  Widget _buildReceiptTypeChip() {
    final type = _str('receipt_type');
    final source = _str('source').toLowerCase();
    final plus = _num('plus');
    final minus = _num('minus');

    String label;
    IconData icon;
    switch (type) {
      case 'attendance_request':
        label = 'Attendance Request';
        icon = Icons.assignment_turned_in_outlined;
      case 'attendance':
        label = 'Attendance Receipt';
        icon = Icons.event_available_outlined;
      case 'wallet':
        if (source.contains('attendance')) {
          label = 'Wallet · Attendance';
          icon = Icons.account_balance_wallet_outlined;
        } else if (plus > 0 && minus == 0) {
          label = 'Add Money to Wallet';
          icon = Icons.add_card_outlined;
        } else if (minus > 0 && plus == 0) {
          label = 'Wallet Deduction';
          icon = Icons.remove_circle_outline;
        } else {
          label = 'Wallet Transaction';
          icon = Icons.account_balance_wallet_outlined;
        }
      default:
        label = 'Receipt';
        icon = Icons.receipt_long_outlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Rejection Reason ─────────────────────────────────

  List<Widget> _buildRejectionReason() {
    final status = _str('status').toLowerCase();
    if (!status.contains('reject') && !status.contains('cancel')) return [];

    // Try multiple possible backend keys for the reason text.
    String reason = '';
    for (final key in const [
      'rejection_reason',
      'reject_reason',
      'rejected_reason',
      'reason_of_reject',
      'reject_note',
      'cancel_reason',
      'cancellation_reason',
      'reason',
      'note',
      'notes',
    ]) {
      final v = _str(key);
      if (v.isNotEmpty) {
        reason = v;
        break;
      }
    }
    if (reason.isEmpty) return [];

    final isReject = status.contains('reject');
    final accent = isReject ? AppColors.error : AppColors.warning;
    final headerLabel =
        isReject ? 'Reason of Rejection' : 'Reason of Cancellation';

    return [
      const SizedBox(height: 4),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: accent),
                const SizedBox(width: 8),
                Text(
                  headerLabel,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              reason,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  // ─── Common Info Rows ─────────────────────────────────

  List<Widget> _buildInfoRows() {
    final rows = <Widget>[];
    final type = _str('receipt_type');
    final isWalletRequest = type == 'wallet_request';

    void addIf(String key, String label) {
      final v = _str(key);
      if (v.isNotEmpty) rows.add(_detailRow(label, v));
    }

    addIf('educational_system', 'Educational System');
    // Class Group is not meaningful for wallet top-up requests — they aren't
    // tied to a class until the money is later spent on attendance.
    if (!isWalletRequest) {
      addIf('class_group', 'Class Group');
    }
    addIf('class_payment_type', 'Payment Type');
    // Fallback: some types use 'payment_type' instead of 'class_payment_type'
    if (_str('class_payment_type').isEmpty) {
      addIf('payment_type', 'Payment Type');
    }
    addIf('confirmed_by', 'Confirmed By');

    // Wallet-request specific: show how much the student paid via InstaPay.
    if (isWalletRequest) {
      final paid = _num('money_paid');
      if (paid > 0) {
        final currency = _str('currency').isEmpty ? 'EGP' : _str('currency');
        rows.add(_detailRow('Paid Amount', '$paid $currency'));
      }
    }

    // Wallet-specific notes — render as a polished block instead of a row.
    final notes = _str('wallet_notes').trim();
    if (notes.isNotEmpty) {
      rows.add(_buildNotesBlock(notes));
    }

    return rows;
  }

  Widget _buildNotesBlock(String notes) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Notes',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            notes,
            style: AppTextStyles.bodyMedium.copyWith(
              fontSize: 14,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ─── InstaPay block ───────────────────────────────────

  /// Renders the InstaPay proof (reference + "View Image" button) regardless
  /// of approval status, whenever the backend reports `has_instapay = true`.
  List<Widget> _buildInstapayBlock() {
    final ip = _map('instapay');
    if (ip.isEmpty) return const [];
    if (ip['has_instapay'] != true) return const [];

    final reference = (ip['transaction_reference'] ?? '').toString().trim();
    final imageUrl = (ip['image_url'] ?? '').toString().trim();
    final hasImage = ip['has_image'] == true && imageUrl.isNotEmpty;
    final hasReference = ip['has_reference'] == true && reference.isNotEmpty;

    if (!hasImage && !hasReference) return const [];

    return [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.account_balance_outlined,
                    size: 16, color: AppColors.accent),
                const SizedBox(width: 6),
                Text(
                  'InstaPay',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            if (hasReference) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reference Number',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          reference,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    color: AppColors.accent,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: reference));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Reference copied'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
            if (hasImage) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showInstapayImage(imageUrl),
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: const Text('View InstaPay Image'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: BorderSide(
                      color: AppColors.accent.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  void _showInstapayImage(String url) {
    // Server requires the same auth/cookies our Dio client carries, so we
    // fetch the bytes ourselves and render via Image.memory inside the
    // dialog. Plain Image.network would hit the host without those headers
    // and get a 403/HTML response → "Failed to load image".
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            FutureBuilder<Uint8List?>(
              future: _fetchInstapayBytes(url),
              builder: (context, snapshot) {
                Widget content;
                if (snapshot.connectionState != ConnectionState.done) {
                  content = Container(
                    height: 240,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                    ),
                  );
                } else if (snapshot.hasData && snapshot.data != null) {
                  content = InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(snapshot.data!, fit: BoxFit.contain),
                    ),
                  );
                } else {
                  content = Container(
                    height: 240,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.broken_image_outlined,
                            color: Colors.white70, size: 40),
                        SizedBox(height: 8),
                        Text(
                          'Failed to load image',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  );
                }
                return content;
              },
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List?> _fetchInstapayBytes(String url) async {
    try {
      final response = await DioClient.instance.dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data == null) return null;
      return Uint8List.fromList(data);
    } catch (e) {
      debugPrint('[InstapayImage] failed to load $url: $e');
      return null;
    }
  }

  // ─── Shared Widgets ───────────────────────────────────

  Widget _buildTotalBox(num total, String currency) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.10),
            AppColors.accent.withValues(alpha: 0.14),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.payments_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Total Paid',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          Text(
            '$total $currency',
            style: AppTextStyles.titleLarge.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow(
      String label, String detail, num amount, String currency) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.05),
            AppColors.accent.withValues(alpha: 0.07),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '$amount $currency',
            style: AppTextStyles.titleLarge.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
