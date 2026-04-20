import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../data/home_repository.dart';
import '../../attendance/data/attendance_repository.dart';

/// Recent Activity screen — shows recent attendances + attendance requests
class RecentActivityScreen extends ConsumerStatefulWidget {
  const RecentActivityScreen({super.key});

  @override
  ConsumerState<RecentActivityScreen> createState() =>
      _RecentActivityScreenState();
}

class _RecentActivityScreenState extends ConsumerState<RecentActivityScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _showingAll = false;

  static const int _initialLimit = 6;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities({bool all = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final appState = ref.read(appStateProvider);
      final homeRepo = ref.read(homeRepositoryProvider);
      final attendanceRepo = ref.read(attendanceRepositoryProvider);

      final limit = all ? null : _initialLimit;

      final results = await Future.wait([
        homeRepo.getRecentAttendance(
            studentId: appState.studentID, limit: limit),
        attendanceRepo.getAttendanceRequestData(
            studentId: appState.studentID, limit: limit),
      ]);

      if (!mounted) return;

      final combined = <Map<String, dynamic>>[];

      // Add recent attendances (have receipts)
      if (results[0].success && results[0].data != null) {
        for (final item in results[0].data!) {
          combined.add({...item, '_type': 'attendance'});
        }
      }

      // Add attendance requests (Pending, Approved, Approved - Attendance Deleted)
      if (results[1].success && results[1].data != null) {
        for (final item in (results[1].data as List<Map<String, dynamic>>)) {
          final status = item['request_status']?.toString().toLowerCase() ?? '';
          if (status == 'pending' || status == 'approved' || status == 'approved - attendance deleted') {
            combined.add({...item, '_type': 'request'});
          }
        }
      }

      setState(() {
        _items = combined;
        _isLoading = false;
        _showingAll = all;
      });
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
        title: const Text('Recent Activity'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _loadActivities(all: _showingAll),
        child: _isLoading
            ? _buildSkeleton()
            : _hasError
                ? _buildError()
                : _items.isEmpty
                    ? const Center(
                        child: EmptyState(
                          icon: Icons.history_rounded,
                          title: 'No Recent Activity',
                          subtitle:
                              'Your recent attendance and requests will appear here',
                        ),
                      )
                    : _buildList(),
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => const SkeletonLoader(
        itemCount: 1,
        itemHeight: 100,
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: 'Pull down to retry',
        action: TextButton(
          onPressed: _loadActivities,
          child: const Text('Retry'),
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _items.length + (_showingAll ? 0 : 1),
      itemBuilder: (context, index) {
        if (index == _items.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 16),
            child: Center(
              child: TextButton.icon(
                onPressed: () => _loadActivities(all: true),
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Show All'),
              ),
            ),
          );
        }
        final item = _items[index];
        final isAttendance = item['_type'] == 'attendance';

        return _buildActivityCard(item, isAttendance, index);
      },
    );
  }

  Widget _buildActivityCard(
      Map<String, dynamic> item, bool isAttendance, int index) {
    final displayName = item['display_name']?.toString() ?? '';
    final instructorName = item['instructor_name']?.toString() ?? '';
    final moneyPaid = item['money_paid']?.toString() ?? '0';
    final currency = item['currency']?.toString() ?? 'EGP';

    // Date display
    final date = isAttendance
        ? (item['added_date2']?.toString() ?? item['date']?.toString() ?? '')
        : (item['request_date']?.toString() ?? '');

    // Status for requests
    final requestStatus = isAttendance
        ? null
        : item['request_status']?.toString();

    // Status color
    Color statusColor;
    Color statusBg;
    IconData statusIcon;
    String statusLabel;
    if (isAttendance) {
      statusColor = const Color(0xFF2E7D32);
      statusBg = const Color(0xFF2E7D32).withValues(alpha: 0.08);
      statusIcon = Icons.check_circle_rounded;
      statusLabel = 'Completed';
    } else {
      switch (requestStatus?.toLowerCase()) {
        case 'pending':
          statusColor = AppColors.warning;
          statusBg = AppColors.warning.withValues(alpha: 0.08);
          statusIcon = Icons.schedule_rounded;
          statusLabel = 'Pending';
        case 'approved':
        case 'accepted':
          statusColor = const Color(0xFF2E7D32);
          statusBg = const Color(0xFF2E7D32).withValues(alpha: 0.08);
          statusIcon = Icons.check_circle_rounded;
          statusLabel = 'Approved';
        case 'approved - attendance deleted':
          statusColor = const Color(0xFFE65100);
          statusBg = const Color(0xFFE65100).withValues(alpha: 0.08);
          statusIcon = Icons.delete_outline_rounded;
          statusLabel = 'Deleted';
        default:
          statusColor = AppColors.error;
          statusBg = AppColors.error.withValues(alpha: 0.08);
          statusIcon = Icons.cancel_rounded;
          statusLabel = requestStatus ?? 'Unknown';
      }
    }

    // Border color
    final borderColor = isAttendance
        ? AppColors.primary
        : statusColor;

    return GestureDetector(
      onTap: isAttendance ? () => _navigateToReceipt(item) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            left: BorderSide(color: borderColor, width: 4),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: icon + name + status badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isAttendance
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : statusBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isAttendance
                          ? Icons.receipt_long_rounded
                          : Icons.fact_check_outlined,
                      color: isAttendance ? AppColors.primary : statusColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppTextStyles.titleLarge.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (instructorName.isNotEmpty)
                          Text(
                            instructorName,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 14, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Bottom row: money + date + arrow
              Row(
                children: [
                  // Money
                  Row(
                    children: [
                      Icon(Icons.payments_outlined,
                          size: 16,
                          color: AppColors.primary.withValues(alpha: 0.6)),
                      const SizedBox(width: 6),
                      Text(
                        '$moneyPaid $currency',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Date
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded,
                          size: 14, color: AppColors.textHint),
                      const SizedBox(width: 4),
                      Text(
                        date,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  if (isAttendance) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: AppColors.textHint,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 60 * index),
          duration: 300.ms,
        );
  }

  void _navigateToReceipt(Map<String, dynamic> activity) {
    final appState = ref.read(appStateProvider);

    // Record activity
    FirestoreCollections.recordActivity(
      studentId: appState.studentID,
      studentName: appState.studentName,
      studentMobile: appState.studentMobile,
      activity: AppConstants.activityCheckAttendance,
      classId: int.tryParse(activity['class_id']?.toString() ?? ''),
      subject: activity['display_name']?.toString(),
    ).catchError((_) => null);

    context.push(RouteNames.universalReceipt, extra: {
      'receiptType': 'attendance',
      'recordId':
          int.tryParse(activity['attendance_id']?.toString() ?? '0') ?? 0,
    });
  }
}
