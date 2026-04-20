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
import '../../home/data/home_repository.dart';

/// Attendance History — shows actual attendance records for current student
class AttendanceRequestListScreen extends ConsumerStatefulWidget {
  const AttendanceRequestListScreen({super.key});

  @override
  ConsumerState<AttendanceRequestListScreen> createState() =>
      _AttendanceRequestListScreenState();
}

class _AttendanceRequestListScreenState
    extends ConsumerState<AttendanceRequestListScreen> {
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _showingAll = false;

  static const int _initialLimit = 6;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool all = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final appState = ref.read(appStateProvider);
      final homeRepo = ref.read(homeRepositoryProvider);

      final result = await homeRepo.getRecentAttendance(
        studentId: appState.studentID,
        limit: all ? null : _initialLimit,
      );

      if (mounted) {
        setState(() {
          _requests = result.data ?? [];
          _isLoading = false;
          _showingAll = all;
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
        title: const Text('Attendance Requests'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _loadData(all: _showingAll),
        child: _isLoading
            ? _buildSkeleton()
            : _hasError
                ? _buildError()
                : _requests.isEmpty
                    ? const Center(
                        child: EmptyState(
                          icon: Icons.fact_check_outlined,
                          title: 'No Requests',
                          subtitle: 'Attendance requests will appear here',
                        ),
                      )
                    : _buildList(),
      ),
    );
  }

  Widget _buildSkeleton() {
    return const SkeletonLoader(
      itemCount: 5,
      itemHeight: 100,
      padding: EdgeInsets.all(16),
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
      itemCount: _requests.length + (_showingAll ? 0 : 1),
      itemBuilder: (context, index) {
        if (index == _requests.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 16),
            child: Center(
              child: TextButton.icon(
                onPressed: () => _loadData(all: true),
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Show All'),
              ),
            ),
          );
        }
        final row = _requests[index];
        return _buildRequestCard(row, index);
      },
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> row, int index) {
    final subject = row['display_name']?.toString() ?? '';
    final amount = row['money_paid']?.toString() ?? '0';
    final addedDate = row['added_date2']?.toString() ?? '';
    final drName = row['instructor_name']?.toString() ?? '';
    final classGroup = row['class_group']?.toString() ?? '';
    final attendanceId = row['attendance_id']?.toString() ?? '';

    return GestureDetector(
      onTap: () => _navigateToReceipt(row),
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: const Border(
          left: BorderSide(color: AppColors.primary, width: 4),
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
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
                    if (drName.isNotEmpty)
                      Text(
                        drName,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                addedDate,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (classGroup.isNotEmpty || attendanceId.isNotEmpty) ...[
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
              ],
            ),
          ],
        ],
      ),
    )).animate().fadeIn(
          delay: Duration(milliseconds: 80 * index),
          duration: 300.ms,
        );
  }

  void _navigateToReceipt(Map<String, dynamic> row) {
    context.push(RouteNames.universalReceipt, extra: {
      'receiptType': 'attendance',
      'recordId':
          int.tryParse(row['attendance_id']?.toString() ?? '0') ?? 0,
    });
  }
}
