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
import '../../instructors/data/instructor_repository.dart';
import 'activity_models.dart';
import 'activity_widgets.dart';
import 'subject_activity_detail_screen.dart';

/// Track Your Request — unified view of every kind of request the student has
/// submitted: Attendance Requests, Wallet Requests (top-ups) and Payment
/// Requests. Grouped by subject; each card is collapsed by default with a
/// quick overview, expanded shows the 5 most recent + "Show More" which opens
/// the per-subject detail with all requests, each one tagged with its type
/// (Attendance Request / Wallet Request / Payment Request) and current state.
class TrackRequestsScreen extends ConsumerStatefulWidget {
  const TrackRequestsScreen({super.key});

  @override
  ConsumerState<TrackRequestsScreen> createState() =>
      _TrackRequestsScreenState();
}

class _TrackRequestsScreenState extends ConsumerState<TrackRequestsScreen> {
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
      final attendanceRepo = ref.read(attendanceRepositoryProvider);
      final classesRepo = ref.read(classesRepositoryProvider);
      final instructorRepo = ref.read(instructorRepositoryProvider);
      final studentId = appState.studentID;

      // All three request inboxes in parallel — wallet requests no longer
      // need a per-class fan-out (backend treats `class_id` as optional and
      // returns rejected rows whose class was never registered too).
      final results = await Future.wait([
        attendanceRepo.getAttendanceRequestData(studentId: studentId),
        instructorRepo.getPaymentRequestData(studentId: studentId),
        classesRepo.getWalletRequestData(studentId: studentId),
      ]);

      final attReqRows =
          (results[0].data as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final payReqRows =
          (results[1].data as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final walletReqRows =
          (results[2].data as List?)?.cast<Map<String, dynamic>>() ?? const [];

      final entries = <ActivityEntry>[];
      for (final row in attReqRows) {
        final e = ActivityEntry.fromAttendanceRequest(row);
        if (e != null) entries.add(e);
      }
      for (final row in payReqRows) {
        final e = ActivityEntry.fromPaymentRequest(row);
        if (e != null) entries.add(e);
      }
      for (final row in walletReqRows) {
        final e = ActivityEntry.fromWalletRequest(row);
        if (e != null) entries.add(e);
      }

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
        title: const Text('Track Your Requests'),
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
            icon: Icons.fact_check_outlined,
            title: 'No Active Requests',
            subtitle: 'Your attendance, wallet and payment requests will '
                'appear here, grouped by subject.',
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
            title: 'Active requests',
            subtitle:
                '${_groups.length} ${_groups.length == 1 ? 'subject' : 'subjects'} · attendance, wallet & payment',
            icon: Icons.fact_check_rounded,
            color: AppColors.warning,
          );
        }
        final group = _groups[index - 1];
        return ActivityGroupCard(
          group: group,
          previewLimit: _previewLimit,
          accentColor: AppColors.warning,
          onShowMore: () => context.push(
            SubjectActivityDetailScreen.route,
            extra: SubjectActivityDetailArgs(
              title: 'Requests · ${group.subject}',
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
