import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../classes/data/classes_repository.dart';
import '../data/home_repository.dart';
import 'activity_models.dart';
import 'activity_widgets.dart';
import 'subject_activity_detail_screen.dart';

/// Attendance Activity — combines attendance records, attendance requests, and
/// "Add Money" wallet transactions for the current student. Grouped by subject
/// with collapsible quick-overview cards (last 5 + "Show More").
class AttendanceActivityScreen extends ConsumerStatefulWidget {
  const AttendanceActivityScreen({super.key});

  @override
  ConsumerState<AttendanceActivityScreen> createState() =>
      _AttendanceActivityScreenState();
}

class _AttendanceActivityScreenState
    extends ConsumerState<AttendanceActivityScreen> {
  static const int _previewLimit = 5;

  List<ActivityGroup> _groups = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final appState = ref.read(appStateProvider);
      final homeRepo = ref.read(homeRepositoryProvider);
      final attendanceRepo = ref.read(attendanceRepositoryProvider);
      final classesRepo = ref.read(classesRepositoryProvider);
      final studentId = appState.studentID;

      // All three sources in parallel — wallet ledger no longer needs a
      // per-class fan-out (backend treats `class_id` as optional).
      final results = await Future.wait([
        homeRepo.getRecentAttendance(studentId: studentId),
        attendanceRepo.getAttendanceRequestData(studentId: studentId),
        classesRepo.getWalletTransactions(studentId: studentId),
      ]);

      final attendanceRows =
          (results[0].data as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final requestRows =
          (results[1].data as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final walletRows =
          (results[2].data as List?)?.cast<Map<String, dynamic>>() ?? const [];

      final entries = <ActivityEntry>[];
      for (final row in attendanceRows) {
        final e = ActivityEntry.fromAttendance(row);
        if (e != null) entries.add(e);
      }
      for (final row in requestRows) {
        final e = ActivityEntry.fromAttendanceRequest(row);
        if (e != null) entries.add(e);
      }
      for (final row in walletRows) {
        final e = ActivityEntry.fromWallet(row);
        if (e != null) entries.add(e);
      }

      // Sort entries by date desc within their original ordering;
      // groupBySubject preserves order so the first entry per group becomes
      // the "last activity".
      entries.sort((a, b) => b.dateSortKey.compareTo(a.dateSortKey));

      final groups = groupBySubject(entries);
      groups.sort((a, b) => b.lastDateDisplay.compareTo(a.lastDateDisplay));

      if (!mounted) return;
      setState(() {
        _groups = groups;
        _isLoading = false;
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
        title: const Text('Attendance Activity'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: _isLoading
            ? _buildSkeleton()
            : _hasError
                ? _buildError()
                : _groups.isEmpty
                    ? _buildEmpty()
                    : _buildList(),
      ),
    );
  }

  Widget _buildSkeleton() => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) =>
            const SkeletonLoader(itemCount: 1, itemHeight: 88),
      );

  Widget _buildError() => Center(
        child: EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Failed to load',
          subtitle: 'Pull down to retry',
          action: TextButton(onPressed: _load, child: const Text('Retry')),
        ),
      );

  Widget _buildEmpty() => ListView(
        padding: const EdgeInsets.only(top: 80),
        children: const [
          EmptyState(
            icon: Icons.event_available_outlined,
            title: 'No Attendance Activity',
            subtitle:
                'Attendances, requests and add-money entries will appear '
                'here, grouped by subject.',
          ),
        ],
      );

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      itemCount: _groups.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ScreenIntroHeader(
            title: 'Attendance overview',
            subtitle:
                '${_groups.length} ${_groups.length == 1 ? 'subject' : 'subjects'} · attendances, requests & top-ups',
            icon: Icons.event_available_rounded,
            color: AppColors.success,
          );
        }
        final group = _groups[index - 1];
        return ActivityGroupCard(
          group: group,
          previewLimit: _previewLimit,
          accentColor: AppColors.success,
          onShowMore: () => context.push(
            SubjectActivityDetailScreen.route,
            extra: SubjectActivityDetailArgs(
              title: group.subject,
              group: group,
            ),
          ),
        ).animate().fadeIn(
              delay: Duration(milliseconds: 50 * (index - 1)),
              duration: 280.ms,
            );
      },
    );
  }
}
