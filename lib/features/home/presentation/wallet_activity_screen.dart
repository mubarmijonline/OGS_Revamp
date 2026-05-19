import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../classes/data/classes_repository.dart';
import 'activity_models.dart';
import 'activity_widgets.dart';
import 'subject_activity_detail_screen.dart';

/// Wallet Activity — all wallet transactions across every registered class,
/// grouped by subject. Each subject card is collapsed by default with a quick
/// overview (count + last-activity date). Expanded shows the 5 most recent
/// entries; "Show More" opens a per-subject detail screen with the full list.
class WalletActivityScreen extends ConsumerStatefulWidget {
  const WalletActivityScreen({super.key});

  @override
  ConsumerState<WalletActivityScreen> createState() =>
      _WalletActivityScreenState();
}

class _WalletActivityScreenState extends ConsumerState<WalletActivityScreen> {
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
      final classesRepo = ref.read(classesRepositoryProvider);

      // Single call — backend now returns the full wallet ledger across
      // every class when `class_id` is omitted.
      final result = await classesRepo.getWalletTransactions(
        studentId: appState.studentID,
      );
      final rows = result.data ?? const <Map<String, dynamic>>[];

      final entries = <ActivityEntry>[];
      for (final row in rows) {
        final e = ActivityEntry.fromWallet(row);
        if (e != null) entries.add(e);
      }

      // Sort newest first within each subject group.
      entries.sort((a, b) => b.dateSortKey.compareTo(a.dateSortKey));

      final groups = groupBySubject(entries);
      // Sort subject groups by their most-recent entry desc.
      groups.sort(
          (a, b) => b.lastDateDisplay.compareTo(a.lastDateDisplay));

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
        title: const Text('Wallet Activity'),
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
            icon: Icons.account_balance_wallet_outlined,
            title: 'No Wallet Activity',
            subtitle: 'Your wallet transactions will appear here, grouped by '
                'subject.',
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
            title: 'Wallet ledger',
            subtitle:
                '${_groups.length} ${_groups.length == 1 ? 'subject' : 'subjects'} · tap a card to expand',
            icon: Icons.account_balance_wallet_rounded,
            color: AppColors.primary,
          );
        }
        final group = _groups[index - 1];
        return ActivityGroupCard(
          group: group,
          previewLimit: _previewLimit,
          accentColor: AppColors.primary,
          onShowMore: () => context.push(
            SubjectActivityDetailScreen.route,
            extra: SubjectActivityDetailArgs(
              title: 'Wallet · ${group.subject}',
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
