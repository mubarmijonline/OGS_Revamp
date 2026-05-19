import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/empty_state.dart';
import 'activity_models.dart';
import 'activity_widgets.dart';

/// Arguments for [SubjectActivityDetailScreen]. Pushed via go_router `extra`.
class SubjectActivityDetailArgs {
  final String title;
  final ActivityGroup group;

  const SubjectActivityDetailArgs({required this.title, required this.group});
}

/// Full transaction list for a single subject. Reached from the "Show More"
/// button on Wallet Activity / Attendance Activity group cards.
class SubjectActivityDetailScreen extends StatelessWidget {
  static const String route = '/subjectActivityDetail';

  const SubjectActivityDetailScreen({super.key, required this.args});

  final SubjectActivityDetailArgs args;

  @override
  Widget build(BuildContext context) {
    final entries = args.group.entries;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(args.title, overflow: TextOverflow.ellipsis),
        centerTitle: true,
      ),
      body: entries.isEmpty
          ? const Center(
              child: EmptyState(
                icon: Icons.inbox_outlined,
                title: 'No Transactions',
                subtitle: 'There are no entries for this subject.',
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              itemCount: entries.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _buildHero(context);
                final i = index - 1;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEDEFF3)),
                  ),
                  child: ActivityEntryTile(entry: entries[i]),
                ).animate().fadeIn(
                      delay: Duration(milliseconds: 30 * i),
                      duration: 240.ms,
                    );
              },
            ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final group = args.group;
    final breakdown = group.kindBreakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.subject.isEmpty ? '—' : group.subject,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    if (group.instructor.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              group.instructor,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (group.lastDateFormatted.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 6),
                Text(
                  'Last activity · ${group.lastDateFormatted}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
          if (breakdown.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: breakdown
                  .map((e) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${e.value} ${_shortKindLabel(e.key)}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  static String _shortKindLabel(ActivityKind k) {
    switch (k) {
      case ActivityKind.attendance:
        return 'Attendance';
      case ActivityKind.attendanceRequest:
        return 'Att. Req.';
      case ActivityKind.wallet:
        return 'Wallet';
      case ActivityKind.walletRequest:
        return 'Top-up';
      case ActivityKind.paymentRequest:
        return 'Payment';
    }
  }
}
