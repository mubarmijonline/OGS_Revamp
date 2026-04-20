import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../home/data/home_repository.dart';
import '../data/classes_repository.dart';

/// Wallet Transaction History — two tabs: Transactions + Requests
/// Shows current class label (read-only), wallet balance header, "Add Transactions" FAB.
class WalletTransactionScreen extends ConsumerStatefulWidget {
  final int classId;
  final int studentId;
  final String? subject;
  final int walletBalance;
  final String drName;

  const WalletTransactionScreen({
    super.key,
    required this.classId,
    required this.studentId,
    this.subject,
    this.walletBalance = 0,
    this.drName = '',
  });

  @override
  ConsumerState<WalletTransactionScreen> createState() =>
      _WalletTransactionScreenState();
}

class _WalletTransactionScreenState
    extends ConsumerState<WalletTransactionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _transactions = [];
  bool _loadingRequests = true;
  bool _loadingTransactions = true;

  late int _selectedClassId;
  late String _selectedSubject;
  late String _selectedDrName;
  late int _walletBalance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedClassId = widget.classId;
    _selectedSubject = widget.subject ?? '';
    _selectedDrName = widget.drName;
    _walletBalance = widget.walletBalance;
    _loadData();
  }

  /// Load wallet data for the current class
  Future<void> _loadData() async {
    setState(() {
      _loadingRequests = true;
      _loadingTransactions = true;
    });

    final repo = ref.read(classesRepositoryProvider);

    // Load both in parallel
    final results = await Future.wait([
      repo.getWalletRequestData(
        studentId: widget.studentId,
        classId: _selectedClassId,
      ),
      repo.getWalletTransactions(
        studentId: widget.studentId,
        classId: _selectedClassId,
      ),
    ]);

    if (mounted) {
      setState(() {
        _requests = results[0].data ?? [];
        _transactions = results[1].data ?? [];
        _loadingRequests = false;
        _loadingTransactions = false;
      });
    }

    // Also refresh wallet balance
    _refreshWalletBalance();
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

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Wallet Transactions'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          unselectedLabelStyle: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w400,
            color: Colors.white60,
          ),
          tabs: const [
            Tab(text: 'Transactions'),
            Tab(text: 'Requests'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addWalletTransaction',
        onPressed: () => context.push(
          RouteNames.walletRequest,
          extra: {
            'classId': _selectedClassId,
            'studentId': widget.studentId,
            'subject': _selectedSubject,
            'drName': _selectedDrName,
            'paymentType': 'session',
            'walletBalance': _walletBalance,
          },
        ),
        backgroundColor: AppColors.accent,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Transactions',
            style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          // Read-only class label (no dropdown — user already selected class)
          _buildClassLabel(),

          // Wallet balance header card
          _buildBalanceCard(),

          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTransactionsTab(),
                _buildRequestsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Read-only class label — shows current class name & instructor
  Widget _buildClassLabel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                  _selectedSubject.isNotEmpty
                      ? _selectedSubject
                      : 'Class $_selectedClassId',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (_selectedDrName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(_selectedDrName,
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
    ).animate().fadeIn(duration: 300.ms);
  }

  /// Wallet balance header
  Widget _buildBalanceCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.15),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: AppColors.accent,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Wallet Balance',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                Text(
                  '$_walletBalance EGP',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn();
  }

  // ──────────────── Tab 1: Transactions ────────────────

  Widget _buildTransactionsTab() {
    if (_loadingTransactions) return _buildSkeleton();
    if (_transactions.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'No Transactions',
          subtitle: 'Wallet transactions will appear here',
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.accent,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _transactions.length,
        itemBuilder: (context, index) {
          final row = _transactions[index];
          return _buildTransactionItem(row, index);
        },
      ),
    );
  }

  /// Transaction card — PRD: mobile_source, added_date2, balance
  /// Also shows plus/minus breakdown from API
  Widget _buildTransactionItem(Map<String, dynamic> row, int index) {
    final balance = _safeNum(row['balance']);
    final plus = _safeNum(row['plus']);
    final minus = _safeNum(row['minus']);
    final mobileSource =
        row['mobile_source']?.toString() ?? row['source']?.toString() ?? '';
    final date = row['added_date2']?.toString() ?? row['date']?.toString() ?? '';
    final classGroup = row['class_group']?.toString() ?? '';
    final instructorName = row['instructor_name']?.toString() ?? '';

    // Determine if this is a credit (+) or debit (-)
    final isCredit = plus > 0;
    final amountColor = isCredit ? AppColors.success : AppColors.error;
    final amountPrefix = isCredit ? '+' : (minus > 0 ? '-' : '');
    final displayAmount = isCredit ? plus : (minus > 0 ? minus : balance);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(
            color: isCredit ? AppColors.success : AppColors.accent,
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Amount + Balance
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: amountColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isCredit
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    color: amountColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                // Amount + Source
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$amountPrefix$displayAmount EGP',
                        style: AppTextStyles.titleLarge.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: amountColor,
                        ),
                      ),
                      if (mobileSource.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          mobileSource,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                // Running balance
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Balance',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        '$balance',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Divider
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                height: 1,
                color: Colors.grey.withValues(alpha: 0.15),
              ),
            ),

            // Bottom details row
            Row(
              children: [
                // Date
                Expanded(
                  child: _detailChip(Icons.access_time_rounded, date),
                ),
                if (classGroup.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _detailChip(Icons.group_outlined, classGroup),
                ],
                if (instructorName.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _detailChip(Icons.person_outline, instructorName),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 60 * index),
          duration: 300.ms,
        );
  }

  // ──────────────── Tab 2: Requests ────────────────

  Widget _buildRequestsTab() {
    if (_loadingRequests) return _buildSkeleton();
    if (_requests.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: Icons.request_page_outlined,
          title: 'No Wallet Requests',
          subtitle: 'Your wallet top-up requests will appear here',
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.accent,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _requests.length,
        itemBuilder: (context, index) {
          final row = _requests[index];
          return _buildRequestItem(row, index);
        },
      ),
    );
  }

  /// Request card — PRD: wallet_request_id, display_name, instructor_name,
  /// request_date, approved_date (if not Pending), request_status
  Widget _buildRequestItem(Map<String, dynamic> row, int index) {
    final requestId = row['wallet_request_id']?.toString() ?? '';
    final displayName =
        row['display_name']?.toString() ?? row['subject']?.toString() ?? '';
    final instructorName = row['instructor_name']?.toString() ?? '';
    final requestDate = row['request_date']?.toString() ?? '';
    final approvedDate = row['approved_date']?.toString() ?? '';
    final status = row['request_status']?.toString() ?? '';

    // Status styling
    Color statusBorderColor;
    switch (status.toLowerCase()) {
      case 'approved':
        statusBorderColor = AppColors.success;
        break;
      case 'pending':
        statusBorderColor = AppColors.warning;
        break;
      default:
        statusBorderColor = AppColors.error;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: statusBorderColor, width: 4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Request ID + Status badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: statusBorderColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.receipt_long_rounded,
                    color: statusBorderColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (requestId.isNotEmpty)
                        Text(
                          'Request #$requestId',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (displayName.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          displayName,
                          style: AppTextStyles.titleLarge.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (status.isNotEmpty) StatusBadge.fromStatus(status),
              ],
            ),

            // Divider
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                height: 1,
                color: Colors.grey.withValues(alpha: 0.15),
              ),
            ),

            // Details grid
            if (instructorName.isNotEmpty)
              _detailRow(Icons.person_outline, 'Instructor', instructorName),
            if (requestDate.isNotEmpty) ...[
              const SizedBox(height: 8),
              _detailRow(
                  Icons.calendar_today_outlined, 'Request Date', requestDate),
            ],
            if (approvedDate.isNotEmpty &&
                status.toLowerCase() != 'pending') ...[
              const SizedBox(height: 8),
              _detailRow(Icons.check_circle_outline, 'Response Date',
                  approvedDate),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 60 * index),
          duration: 300.ms,
        );
  }

  // ──────────────── Helpers ────────────────

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _detailChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  int _safeNum(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  Widget _buildSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => const SkeletonLoader(
        itemCount: 1,
        itemHeight: 80,
      ),
    );
  }
}
