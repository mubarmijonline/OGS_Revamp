import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/instructor_repository.dart';

/// Payment Request List — shows all payment requests for the current student
class PaymentRequestListScreen extends ConsumerStatefulWidget {
  const PaymentRequestListScreen({super.key});

  @override
  ConsumerState<PaymentRequestListScreen> createState() =>
      _PaymentRequestListScreenState();
}

class _PaymentRequestListScreenState
    extends ConsumerState<PaymentRequestListScreen> {
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(instructorRepositoryProvider);

      final result = await repo.getPaymentRequestData(
        studentId: appState.studentID,
      );

      if (mounted) {
        setState(() {
          _requests = result.data ?? [];
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  /// Map approved_flag to status string
  String _statusFromFlag(dynamic flag) {
    if (flag == null) return 'Pending';
    final val = flag.toString();
    if (val == '1') return 'Approved';
    if (val == '0') return 'Rejected';
    return 'Pending';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Payment Requests'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadData,
        child: _isLoading
            ? const SkeletonLoader(
                itemCount: 5,
                itemHeight: 100,
                padding: EdgeInsets.all(16),
              )
            : _hasError
                ? _buildError()
                : _requests.isEmpty
                    ? const Center(
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No Requests',
                          subtitle: 'Payment requests will appear here',
                        ),
                      )
                    : _buildList(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: 'Pull down to retry',
        action: AppButton(
          label: 'Retry',
          onPressed: _loadData,
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _requests.length,
      itemBuilder: (context, index) {
        final row = _requests[index];
        return _buildRequestCard(row, index);
      },
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> row, int index) {
    final subject = row['display_name']?.toString() ??
        row['class_id']?.toString() ??
        'Class';
    final approvedFlag = row['approved_flag'];
    final status = _statusFromFlag(approvedFlag);
    final amount = row['money_paid']?.toString() ?? '0';
    final rawDate = row['request_date']?.toString() ?? '';
    final transactionRef = row['transaction_reference']?.toString() ?? '';
    final requestId = row['payment_request_id']?.toString() ?? '';
    final studentName = row['student_name']?.toString() ?? '';

    // Format date
    String formattedDate = rawDate;
    try {
      if (rawDate.isNotEmpty) {
        final parsed = DateTime.tryParse(rawDate);
        if (parsed != null) {
          formattedDate = DateFormat('E, d MMM h:mm a').format(parsed);
        }
      }
    } catch (_) {}

    // Status color for left border
    Color statusColor;
    switch (status.toLowerCase()) {
      case 'approved':
        statusColor = AppColors.success;
        break;
      case 'rejected':
        statusColor = AppColors.error;
        break;
      default:
        statusColor = AppColors.accent;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: statusColor, width: 4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: AppTextStyles.titleLarge.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (studentName.isNotEmpty)
                      Text(
                        studentName,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              StatusBadge.fromStatus(status),
            ],
          ),
          const SizedBox(height: 12),

          // Amount & date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '$amount EGP',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formattedDate,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),

          // Reference & ID
          if (transactionRef.isNotEmpty || requestId.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (requestId.isNotEmpty)
                  Text(
                    'ID: $requestId',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                if (transactionRef.isNotEmpty)
                  Flexible(
                    child: Text(
                      'Ref: $transactionRef',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 80 * index),
          duration: 300.ms,
        );
  }
}
