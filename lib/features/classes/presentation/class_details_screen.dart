import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../home/data/home_repository.dart';
import '../data/classes_repository.dart';

/// Class Details screen — hero header, tabs (Activity + Summary), action buttons
class ClassDetailsScreen extends ConsumerStatefulWidget {
  final int classId;
  final String subject;
  final int studentId;
  final String drName;
  final int wallet;
  final String paymentType;
  final dynamic classFees;
  final dynamic totalPaid;
  final int remaining;
  final int refundAmount;
  final int noGroups;
  final bool showAttendanceButton;
  final int? tempSessionPrice;
  final String? appointmentClassGroup;
  final int? appointmentGroupId;
  final int? appointmentId;
  final String? startTime;
  final String? endTime;
  final String? appointmentRoom;

  const ClassDetailsScreen({
    super.key,
    required this.classId,
    required this.subject,
    required this.studentId,
    required this.drName,
    required this.wallet,
    required this.paymentType,
    this.classFees,
    this.totalPaid,
    this.remaining = 0,
    this.refundAmount = 0,
    this.noGroups = 1,
    this.showAttendanceButton = false,
    this.tempSessionPrice,
    this.appointmentClassGroup,
    this.appointmentGroupId,
    this.appointmentId,
    this.startTime,
    this.endTime,
    this.appointmentRoom,
  });

  @override
  ConsumerState<ClassDetailsScreen> createState() =>
      _ClassDetailsScreenState();
}

class _ClassDetailsScreenState extends ConsumerState<ClassDetailsScreen> {
  List<Map<String, dynamic>> _attendanceHistory = [];
  double? _rating;
  int _walletBalance = 0;

  @override
  void initState() {
    super.initState();
    _walletBalance = widget.wallet;
    _loadRating();
    _fetchWalletBalance();
    _loadAttendanceHistory();
  }

  /// Fetch wallet balance from API (API 13)
  Future<void> _fetchWalletBalance() async {
    try {
      final repo = ref.read(homeRepositoryProvider);
      final result = await repo.getWalletBalance(
        studentId: widget.studentId,
        classId: widget.classId,
      );
      if (mounted && result.data != null) {
        setState(() => _walletBalance = result.data!);
      }
    } catch (_) {}
  }

  /// Load attendance history from API
  Future<void> _loadAttendanceHistory() async {
    try {
      final repo = ref.read(classesRepositoryProvider);
      final result = await repo.getAttendanceHistory(
        studentId: widget.studentId,
        classId: widget.classId,
      );
      if (mounted) {
        setState(() {
          _attendanceHistory = result.data ?? [];
        });
      }
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  Future<void> _loadRating() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('rating')
          .where('class_id', isEqualTo: widget.classId)
          .where('student_id', isEqualTo: widget.studentId)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty && mounted) {
        setState(() {
          _rating = double.tryParse(snapshot.docs.first.data()['rating']?.toString() ?? '');
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: _circleIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => context.pop(),
          ),
        ),
      ),
      body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBalanceHero().animate().fadeIn(duration: 350.ms).slideY(
                  begin: 0.05, end: 0, duration: 350.ms, curve: Curves.easeOut),
              const SizedBox(height: 18),
              _buildQuickActions().animate().fadeIn(
                  delay: 80.ms, duration: 350.ms),
              const SizedBox(height: 22),
              _buildHistorySection().animate().fadeIn(
                  delay: 160.ms, duration: 350.ms),
            ],
          ),
        ),
    );
  }

  // ─────────────────────── Balance Hero Card ───────────────────────

  Widget _buildBalanceHero() {
    final isSession = widget.paymentType.toLowerCase() == 'session';
    final fees = (widget.classFees is num)
        ? (widget.classFees as num).toInt()
        : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;
    final paid = (widget.totalPaid is num)
        ? (widget.totalPaid as num).toInt()
        : int.tryParse(widget.totalPaid?.toString() ?? '0') ?? 0;
    final remaining = widget.remaining;

    final headlineLabel =
        isSession ? 'Wallet Balance' : 'Remaining';
    final headlineValue =
        isSession ? _walletBalance : remaining;
    final headlineColor = isSession
        ? Colors.white
        : (remaining > 0
            ? AppColors.accentLight
            : Colors.white);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Subject + instructor + rating
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.menu_book_rounded,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.subject,
                      style: AppTextStyles.titleLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ID: ${widget.classId}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: Colors.white60,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            color: Colors.white70, size: 13),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            widget.drName,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: Colors.white70,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_rating != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 14),
                      const SizedBox(width: 2),
                      Text(
                        _rating!.toStringAsFixed(1),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.accentLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          // Headline value
          Text(
            headlineLabel,
            style: AppTextStyles.bodySmall.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$headlineValue',
                style: AppTextStyles.displayLarge.copyWith(
                  color: headlineColor,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'EGP',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isSession ? 'Session Payment' : 'Class Payment',
            style: AppTextStyles.caption.copyWith(
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 18),
          // Income / Expense pills row
          Row(
            children: [
              Expanded(
                child: _statPill(
                  icon: isSession
                      ? Icons.south_west_rounded
                      : Icons.account_balance_wallet_rounded,
                  label: isSession ? 'Session Price' : 'Course Fees',
                  value: '$fees',
                ),
              ),
              if (!isSession) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _statPill(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Total Paid',
                    value: '$paid',
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.accentLight, size: 14),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 10,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  '$value EGP',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────── Quick Actions Grid ───────────────────────

  Widget _buildQuickActions() {
    final isSession = widget.paymentType.toLowerCase() == 'session';
    final actions = <_QuickAction>[
      if (widget.showAttendanceButton)
        _QuickAction(
          icon: Icons.fact_check_outlined,
          label: 'Attendance',
          highlight: true,
          onTap: _onAttendanceTap,
        ),
      if (isSession)
        _QuickAction(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Wallet',
          onTap: _onWalletTap,
        )
      else
        _QuickAction(
          icon: Icons.payment_rounded,
          label: 'Pay',
          onTap: _onPayTap,
        ),
      _QuickAction(
        icon: Icons.star_outline_rounded,
        label: 'Rate',
        onTap: _onRateTap,
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final a in actions)
            Expanded(child: _quickActionTile(a)),
        ],
      ),
    );
  }

  Widget _quickActionTile(_QuickAction a) {
    return InkWell(
      onTap: a.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: a.highlight
                    ? AppColors.accent
                    : AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                boxShadow: a.highlight
                    ? [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                a.icon,
                color: a.highlight ? AppColors.textOnAccent : AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              a.label,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────── History Section ───────────────────────

  Widget _buildHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Row(
            children: [
              Text(
                'Attendance History',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (_attendanceHistory.length > 5)
                Text(
                  'See All',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.accentDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        if (_attendanceHistory.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Icon(Icons.event_busy_rounded,
                    size: 36, color: AppColors.textHint),
                const SizedBox(height: 8),
                Text(
                  'No attendance yet',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                for (int i = 0; i < _attendanceHistory.take(5).length; i++) ...[
                  _historyRow(_attendanceHistory[i]),
                  if (i < _attendanceHistory.take(5).length - 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(
                        height: 1,
                        color: AppColors.divider.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _historyRow(Map<String, dynamic> row) {
    final date = row['date']?.toString() ?? '';
    final time = row['time']?.toString() ?? '';
    final group = row['class_group']?.toString() ?? widget.subject;
    final attendanceId =
        int.tryParse(row['attendance_id']?.toString() ?? '') ?? 0;

    // Resolve amount (money_paid is a double per backend spec; fall back to aliases)
    final amount = _readAmount(row);
    final currency = (row['currency']?.toString().isNotEmpty ?? false)
        ? row['currency'].toString()
        : 'EGP';
    final paidVia = row['paid_via']?.toString() ?? '';

    // Color rule: green when positive (credit/paid), red when negative, grey when zero
    final Color amountColor = amount > 0
        ? const Color(0xFF16A34A) // green
        : amount < 0
            ? AppColors.error
            : AppColors.textSecondary;

    final amountText = _formatAmount(amount, currency);
    final paidViaLabel = _paidViaLabel(paidVia);
    final paidViaIcon = _paidViaIcon(paidVia);

    return InkWell(
      onTap: attendanceId > 0
          ? () => _openAttendanceReceipt(attendanceId)
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: amountColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(paidViaIcon, color: amountColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded,
                          size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          time.isNotEmpty ? '$date · $time' : date,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (paidViaLabel.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: amountColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        paidViaLabel,
                        style: AppTextStyles.caption.copyWith(
                          color: amountColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountText,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: amountColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  currency,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: AppColors.textSecondary.withValues(alpha: 0.6)),
          ],
        ),
      ),
    );
  }

  double _readAmount(Map<String, dynamic> row) {
    const keys = [
      'money_paid',
      'actual_money_paid',
      'total_money_paid',
      'wallet_amount',
      'amount_paid',
      'paid_amount',
    ];
    for (final k in keys) {
      final v = row[k];
      if (v == null) continue;
      if (v is num) return v.toDouble();
      final parsed = double.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
    return 0.0;
  }

  String _formatAmount(double amount, String currency) {
    final abs = amount.abs();
    final str = abs == abs.roundToDouble()
        ? abs.toStringAsFixed(0)
        : abs.toStringAsFixed(2);
    return str;
  }

  String _paidViaLabel(String paidVia) {
    switch (paidVia) {
      case 'cash':
        return 'Paid via Cash';
      case 'wallet':
        return 'Paid via Wallet';
      case 'attendance_request':
        return 'Attendance Request';
      case 'session_price':
        return 'Session Price';
      case '':
      case 'unknown':
        return '';
      default:
        return paidVia.replaceAll('_', ' ');
    }
  }

  IconData _paidViaIcon(String paidVia) {
    switch (paidVia) {
      case 'cash':
        return Icons.payments_rounded;
      case 'wallet':
        return Icons.account_balance_wallet_rounded;
      case 'attendance_request':
        return Icons.how_to_reg_rounded;
      case 'session_price':
        return Icons.receipt_long_rounded;
      default:
        return Icons.check_circle_outline_rounded;
    }
  }

  void _openAttendanceReceipt(int attendanceId) {
    context.push(RouteNames.universalReceipt, extra: {
      'receiptType': 'attendance',
      'recordId': attendanceId,
    });
  }

  // ─────────────────────── Helpers ───────────────────────

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: AppColors.primary.withValues(alpha: 0.15),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
      ),
    );
  }

  void _onAttendanceTap() {
    final totalPaidInt = (widget.totalPaid is num)
        ? (widget.totalPaid as num).toInt()
        : int.tryParse(widget.totalPaid?.toString() ?? '0') ?? 0;
    final classFeesInt = (widget.classFees is num)
        ? (widget.classFees as num).toInt()
        : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;
    context.push(RouteNames.attendanceRequest, extra: {
      'classId': widget.classId,
      'subject': widget.subject,
      'studentId': widget.studentId,
      'drName': widget.drName,
      'wallet': _walletBalance,
      'paymentType': widget.paymentType,
      'classFees': widget.classFees,
      'classFeeTotal': classFeesInt,
      'totalPaid': totalPaidInt,
      'remaining': widget.remaining,
      'refundAmount': widget.refundAmount,
      'noGroups': widget.noGroups,
      'tempSessionPrice': widget.tempSessionPrice,
      'appointmentClassGroup': widget.appointmentClassGroup,
      'appointmentGroupId': widget.appointmentGroupId,
      'appointmentId': widget.appointmentId,
      'startTime': widget.startTime,
      'endTime': widget.endTime,
      'appointmentRoom': widget.appointmentRoom,
    });
  }

  void _onWalletTap() {
    context.push(RouteNames.walletTransaction, extra: {
      'classId': widget.classId,
      'studentId': widget.studentId,
      'subject': widget.subject,
      'walletBalance': _walletBalance,
      'drName': widget.drName,
    });
  }

  void _onPayTap() {
    context.push(RouteNames.paymentRequest, extra: {
      'classId': widget.classId,
      'studentId': widget.studentId,
      'subject': widget.subject,
      'drName': widget.drName,
    });
  }

  void _onRateTap() {
    context.push(RouteNames.ratingPage, extra: {
      'classId': widget.classId,
      'studentId': widget.studentId,
      'subject': widget.subject,
      'drName': widget.drName,
    });
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });
}

