import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_button.dart';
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
      body: CustomScrollView(
        slivers: [
          // Hero header
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: AppColors.primary,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primary, Color(0xFF1A3F6F)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 60, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          widget.subject,
                          style: AppTextStyles.headlineMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_outline,
                                color: Colors.white70, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                widget.drName,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: Colors.white70,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Rating display
                        if (_rating != null)
                          Row(
                            children: [
                              ...List.generate(5, (i) {
                                return Icon(
                                  i < _rating!.round()
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: AppColors.accent,
                                  size: 18,
                                );
                              }),
                              const SizedBox(width: 6),
                              Text(
                                _rating!.toStringAsFixed(1),
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => context.pop(),
            ),
          ),

          // Summary content
          SliverToBoxAdapter(
            child: _buildSummaryTab(),
          ),
        ],
      ),

      // Action buttons
      bottomNavigationBar: _buildActionButtons(),
    );
  }

  Widget _buildSummaryTab() {
    final isSession = widget.paymentType.toLowerCase() == 'session';
    final fees = (widget.classFees is num)
        ? (widget.classFees as num).toInt()
        : int.tryParse(widget.classFees?.toString() ?? '0') ?? 0;
    final paid = (widget.totalPaid is num)
        ? (widget.totalPaid as num).toInt()
        : int.tryParse(widget.totalPaid?.toString() ?? '0') ?? 0;
    final refund = widget.refundAmount;
    // Use server-computed remaining directly (backend: class_fees - total_paid + refund_amount)
    final remaining = widget.remaining;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // ── Payment Receipt Card ──
          Container(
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
                  Text(
                    'Payment Information',
                    style: AppTextStyles.titleLarge.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isSession ? 'Session Payment' : 'Class Payment',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  if (isSession) ...[
                    _receiptRow('Wallet Balance', '$_walletBalance EGP'),
                    const SizedBox(height: 4),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                  ],

                  // Financial Breakdown
                  if (isSession) ...[
                    _receiptRow('Session Price', '$fees EGP'),
                    _receiptRow('Total Refund', '$refund EGP'),
                  ] else ...[
                    _receiptRow('Course Fees', '$fees EGP'),
                    _receiptRow('Total Paid', '$paid EGP'),
                    _receiptRow('Total Refund', '$refund EGP'),

                    // Remaining highlight (class only)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: remaining > 0
                            ? AppColors.error.withValues(alpha: 0.06)
                            : AppColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Remaining',
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: remaining > 0
                                  ? AppColors.error
                                  : AppColors.primary,
                            ),
                          ),
                          Text(
                            '$remaining EGP',
                            style: AppTextStyles.titleLarge.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: remaining > 0
                                  ? AppColors.error
                                  : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // Info rows
                  _receiptRow('Payment Type', widget.paymentType),
                ],
              ),
            ),
          ).animate().fadeIn(duration: 400.ms),

          // ── Attendance History Card ──
          if (_attendanceHistory.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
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
                    Text(
                      'Attendance History',
                      style: AppTextStyles.titleLarge.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                    ..._attendanceHistory.take(5).map((row) {
                      final date = row['date']?.toString() ?? '';
                      final amount = row['money_paid']?.toString() ?? '0';
                      return _receiptRow(date, '$amount EGP');
                    }),
                  ],
                ),
              ),
            ).animate().fadeIn(duration: 400.ms, delay: 100.ms),
          ],
        ],
      ),
    );
  }

  Widget _receiptRow(String label, String value) {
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

  Widget _buildActionButtons() {
    final isSession = widget.paymentType.toLowerCase() == 'session';
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      top: false,
      child: Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (widget.showAttendanceButton)
            Expanded(
              child: AppButton(
                label: 'Attendance',
                variant: AppButtonVariant.primary,
                icon: Icons.fact_check_outlined,
                onPressed: () {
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
                },
              ),
            ),
          if (widget.showAttendanceButton)
            const SizedBox(width: 8),
          // PRD: session → Wallet button, class → no wallet button
          if (isSession)
            Expanded(
              child: AppButton(
                label: 'Wallet',
                variant: AppButtonVariant.accent,
                icon: Icons.account_balance_wallet_outlined,
                onPressed: () {
                  context.push(RouteNames.walletTransaction, extra: {
                    'classId': widget.classId,
                    'studentId': widget.studentId,
                    'subject': widget.subject,
                    'walletBalance': _walletBalance,
                    'drName': widget.drName,
                  });
                },
              ),
            ),
          // Class payment type → Pay Money button
          if (!isSession)
            Expanded(
              child: AppButton(
                label: 'Pay Money',
                variant: AppButtonVariant.accent,
                icon: Icons.payment_rounded,
                onPressed: () {
                  context.push(RouteNames.paymentRequest, extra: {
                    'classId': widget.classId,
                    'studentId': widget.studentId,
                    'subject': widget.subject,
                    'drName': widget.drName,
                  });
                },
              ),
            ),
          if (isSession || widget.showAttendanceButton)
            const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.star_outline_rounded),
            color: AppColors.accent,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.accent.withValues(alpha: 0.1),
            ),
            onPressed: () {
              context.push(RouteNames.ratingPage, extra: {
                'classId': widget.classId,
                'studentId': widget.studentId,
                'subject': widget.subject,
                'drName': widget.drName,
              });
            },
            tooltip: 'Rate',
          ),
        ],
      ),
      ),
    );
  }
}

