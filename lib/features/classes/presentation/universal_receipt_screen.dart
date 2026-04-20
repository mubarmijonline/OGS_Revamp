import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/route_names.dart';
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
    if (_data != null && widget.receiptType == 'attendance_request') {
      final status = (_data?['status'] ?? '').toString().toLowerCase();
      final isFinal = status == 'rejected' ||
          status == 'approved - attendance deleted' ||
          status == 'cancelled' ||
          status == 'canceled';
      final isAlreadyConfirmed = status == 'confirmed' ||
          status == 'accepted' ||
          status == 'approved';
      if (isAlreadyConfirmed) {
        // Opened a card that was already approved/confirmed — celebrate now
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _triggerConfirmation();
        });
      } else if (!isFinal) {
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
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
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // QR Code
          if (qrData.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: BarcodeWidget(
                barcode: Barcode.qrCode(),
                data: qrData,
                width: 130,
                height: 130,
                color: AppColors.primary,
              ),
            ),

          if (receiptId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              receiptId,
              style: AppTextStyles.titleLarge.copyWith(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          // Status badge
          if (status.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
                  fontSize: 12,
                ),
              ),
            ),
          ],

          if (dateDisplay.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              dateDisplay,
              style: AppTextStyles.bodySmall.copyWith(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 13,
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

            // ── Class payment info (course fees) ──
            ..._buildClassPaymentInfo(currency),

            // ── Price breakdown ──
            ..._buildPriceBreakdown(currency),

            // ── Wallet info ──
            ..._buildWalletInfo(currency),

            // ── Finance entries ──
            ..._buildFinanceEntries(currency),

            // ── Common info rows ──
            ..._buildInfoRows(),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms);
  }

  // ─── Payment Section ──────────────────────────────────

  List<Widget> _buildPaymentSection(String currency) {
    final type = _str('receipt_type');
    final widgets = <Widget>[];

    switch (type) {
      case 'attendance_request':
        final moneyPaid = _num('money_paid');
        final paymentMethod = _str('payment_method');
        if (moneyPaid > 0) {
          widgets.add(_detailRow('Money Paid', '$moneyPaid $currency'));
        }
        if (paymentMethod.isNotEmpty) {
          widgets.add(_detailRow('Payment Method', paymentMethod));
        }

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
        if (paymentMethod.isNotEmpty) {
          widgets.add(_detailRow('Payment Method', paymentMethod));
        }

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
    if (breakdown.isEmpty) return [];

    final widgets = <Widget>[
      Text(
        'Price Breakdown',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
    ];

    num pbNum(String key) =>
        breakdown[key] is num ? breakdown[key] as num : 0;

    // Session
    final sessionPrice = pbNum('session_price');
    final sessionCount = pbNum('session_count');
    final sessionTotal = pbNum('session_total');
    if (sessionTotal > 0) {
      widgets.add(_breakdownRow(
          'Session', '$sessionPrice × $sessionCount', '$sessionTotal'));
    }

    // Mock
    final mockPrice = pbNum('mock_price');
    final mockCount = pbNum('mock_count');
    final mockTotal = pbNum('mock_total');
    if (mockTotal > 0) {
      widgets
          .add(_breakdownRow('Mock', '$mockPrice × $mockCount', '$mockTotal'));
    }

    // Record
    final recordPrice = pbNum('record_price');
    final recordCount = pbNum('record_count');
    final recordTotal = pbNum('record_total');
    if (recordTotal > 0) {
      widgets.add(_breakdownRow(
          'Record', '$recordPrice × $recordCount', '$recordTotal'));
    }

    // Expenses
    final expenses = pbNum('expenses');
    if (expenses > 0) {
      widgets.add(_breakdownRow('Expenses', '', '$expenses'));
    }

    // Total
    final totalMoneyPaid = pbNum('total_money_paid');
    if (totalMoneyPaid > 0) {
      widgets.add(_buildTotalBox(totalMoneyPaid, currency));
    }

    widgets.addAll([
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ]);
    return widgets;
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

  // ─── Finance Entries ──────────────────────────────────

  List<Widget> _buildFinanceEntries(String currency) {
    final entries = _data?['finance_entries'];
    if (entries == null || entries is! List || entries.isEmpty) return [];

    return [
      Text(
        'Finance Entries',
        style: AppTextStyles.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
      const SizedBox(height: 10),
      ...entries.map<Widget>((entry) {
        final e = Map<String, dynamic>.from(entry as Map);
        final title = e['title']?.toString() ?? '';
        final plus = e['plus'] is num ? e['plus'] as num : 0;
        final minus = e['minus'] is num ? e['minus'] as num : 0;
        final financeStatus = e['finance_status']?.toString() ?? '';
        final statusColorHex = e['finance_status_color']?.toString() ?? '';

        Color statusColor = AppColors.textSecondary;
        if (statusColorHex.isNotEmpty) {
          statusColor = _parseColor(statusColorHex, AppColors.textSecondary);
        }

        // Determine amount display
        String amount = '';
        if (plus > 0) amount = '+$plus $currency';
        if (minus > 0) amount = '-$minus $currency';
        if (amount.isEmpty) amount = '0 $currency';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: statusColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title.isNotEmpty)
                      Text(
                        title,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    Text(
                      amount,
                      style: AppTextStyles.bodyMedium
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              if (financeStatus.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    financeStatus,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        );
      }),
      const SizedBox(height: 8),
      const Divider(height: 1),
      const SizedBox(height: 16),
    ];
  }

  // ─── Common Info Rows ─────────────────────────────────

  List<Widget> _buildInfoRows() {
    final rows = <Widget>[];

    void addIf(String key, String label) {
      final v = _str(key);
      if (v.isNotEmpty) rows.add(_detailRow(label, v));
    }

    addIf('educational_system', 'Educational System');
    addIf('class_group', 'Class Group');
    addIf('class_payment_type', 'Payment Type');
    // Fallback: some types use 'payment_type' instead of 'class_payment_type'
    if (_str('class_payment_type').isEmpty) {
      addIf('payment_type', 'Payment Type');
    }
    // Replace 'MobileApp User' / 'mobileApp user' with the student's name
    final rawAddedBy = _str('added_by');
    if (rawAddedBy.isNotEmpty) {
      final displayAddedBy = rawAddedBy.toLowerCase().contains('mobileapp')
          ? ref.read(appStateProvider).studentName
          : rawAddedBy;
      if (displayAddedBy.isNotEmpty) {
        rows.add(_detailRow('Added By', displayAddedBy));
      }
    }
    addIf('approved_by', 'Approved By');
    addIf('approved_date', 'Approved Date');
    addIf('confirmed_by', 'Confirmed By');
    addIf('request_added_by', 'Request Added By');

    // Wallet-specific
    addIf('wallet_notes', 'Notes');

    return rows;
  }

  // ─── Shared Widgets ───────────────────────────────────

  Widget _buildTotalBox(num total, String currency) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          Text(
            '$total $currency',
            style: AppTextStyles.titleLarge.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow(String label, String detail, String amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            amount,
            style: AppTextStyles.bodyMedium
                .copyWith(fontWeight: FontWeight.w700, fontSize: 15),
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
