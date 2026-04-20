import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/home_repository.dart';

/// Payments screen — shows all student receipts from /mobile_student_receipts
/// Tapping a receipt opens the universal receipt detail screen.
class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  List<Map<String, dynamic>> _receipts = [];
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
      final repo = ref.read(homeRepositoryProvider);

      final result = await repo.getStudentReceipts(
        studentId: appState.studentID,
      );

      if (mounted) {
        setState(() {
          _receipts = result.data ?? [];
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Payments'),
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
                : _receipts.isEmpty
                    ? const Center(
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No Payments',
                          subtitle: 'Your payment receipts will appear here',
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
      itemCount: _receipts.length,
      itemBuilder: (context, index) {
        final row = _receipts[index];
        return _buildReceiptCard(row, index);
      },
    );
  }

  Widget _buildReceiptCard(Map<String, dynamic> row, int index) {
    final subject = row['display_name']?.toString() ?? '';
    final receiptId = row['receipt_id']?.toString() ?? '';
    final status = row['status']?.toString() ?? '';
    final statusColorHex = row['status_color']?.toString() ?? '';
    final amount = row['money_paid']?.toString() ?? '0';
    final currency = row['currency']?.toString() ?? 'EGP';
    final date = row['date']?.toString() ?? '';
    final time = row['time']?.toString() ?? '';
    final classGroup = row['class_group']?.toString() ?? '';
    final paymentMethod = row['payment_method']?.toString() ?? '';
    final approvedBy = row['approved_by']?.toString() ?? '';

    // Parse status color from hex
    Color statusColor = AppColors.accent;
    if (statusColorHex.isNotEmpty) {
      try {
        final hex = statusColorHex.replaceFirst('#', '');
        statusColor = Color(int.parse('FF$hex', radix: 16));
      } catch (_) {}
    }

    return GestureDetector(
      onTap: () => _navigateToReceipt(row),
      child: Container(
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
                      if (receiptId.isNotEmpty)
                        Text(
                          receiptId,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                StatusBadge(
                  label: status,
                  backgroundColor: statusColor.withValues(alpha: 0.12),
                  textColor: statusColor,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Amount & date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '$amount $currency',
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
                  time.isNotEmpty ? '$date $time' : date,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),

            // Group, payment method, approved by
            if (classGroup.isNotEmpty ||
                paymentMethod.isNotEmpty ||
                approvedBy.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (classGroup.isNotEmpty)
                    Text(
                      classGroup,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  if (paymentMethod.isNotEmpty)
                    Text(
                      paymentMethod,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 80 * index),
          duration: 300.ms,
        );
  }

  void _navigateToReceipt(Map<String, dynamic> row) {
    final receiptType = row['universal_receipt_type']?.toString() ?? '';
    final recordId =
        int.tryParse(row['universal_record_id']?.toString() ?? '0') ?? 0;

    if (receiptType.isEmpty || recordId == 0) return;

    context.push(RouteNames.universalReceipt, extra: {
      'receiptType': receiptType,
      'recordId': recordId,
    });
  }
}
