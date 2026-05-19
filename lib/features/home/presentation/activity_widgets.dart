import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'activity_models.dart';

/// One row representing a single transaction. Tapping pushes the universal
/// receipt screen.
class ActivityEntryTile extends StatelessWidget {
  const ActivityEntryTile({
    super.key,
    required this.entry,
    this.dense = false,
  });

  final ActivityEntry entry;
  final bool dense;

  Color _kindColor() {
    switch (entry.kind) {
      case ActivityKind.attendance:
        return AppColors.success;
      case ActivityKind.attendanceRequest:
        return AppColors.warning;
      case ActivityKind.wallet:
        return AppColors.primary;
      case ActivityKind.walletRequest:
        return AppColors.accent;
      case ActivityKind.paymentRequest:
        return AppColors.primaryLight;
    }
  }

  IconData _kindIcon() {
    switch (entry.kind) {
      case ActivityKind.attendance:
        return Icons.event_available_rounded;
      case ActivityKind.attendanceRequest:
        return Icons.fact_check_rounded;
      case ActivityKind.wallet:
        return Icons.account_balance_wallet_rounded;
      case ActivityKind.walletRequest:
        return Icons.savings_rounded;
      case ActivityKind.paymentRequest:
        return Icons.receipt_long_rounded;
    }
  }

  String _kindLabel() {
    switch (entry.kind) {
      case ActivityKind.attendance:
        return 'Attendance';
      case ActivityKind.attendanceRequest:
        return 'Attendance Request';
      case ActivityKind.wallet:
        return 'Wallet';
      case ActivityKind.walletRequest:
        return 'Wallet Request';
      case ActivityKind.paymentRequest:
        return 'Payment Request';
    }
  }

  /// Returns a (bg, fg) pair for the status pill based on the lowercased
  /// status text. Falls back to neutral grey for unknown values.
  ({Color bg, Color fg}) _statusColors() {
    final s = (entry.status ?? '').toLowerCase();
    if (s.contains('reject') ||
        s.contains('cancel') ||
        s.contains('deleted')) {
      return (bg: const Color(0xFFFDECEC), fg: AppColors.error);
    }
    if (s.contains('approved') ||
        s.contains('confirmed') ||
        s.contains('accepted')) {
      return (bg: AppColors.successLight, fg: AppColors.success);
    }
    if (s.contains('pending') || s.contains('waiting')) {
      return (bg: AppColors.warningLight, fg: AppColors.warning);
    }
    return (bg: const Color(0xFFEEF1F5), fg: AppColors.textSecondary);
  }

  @override
  Widget build(BuildContext context) {
    final color = _kindColor();
    final amountStr = entry.amount == 0
        ? ''
        : '${entry.amount.toStringAsFixed(0)} ${entry.currency}';
    final showStatus = (entry.status ?? '').isNotEmpty &&
        entry.kind != ActivityKind.attendance;
    final statusPalette = _statusColors();
    final dateText = formatActivityDate(entry.dateDisplay);

    return InkWell(
      onTap: () => context.push(
        RouteNames.universalReceipt,
        extra: universalReceiptExtra(entry),
      ),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: dense ? 10 : 13,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Leading icon block with subtle gradient.
            Container(
              width: dense ? 36 : 42,
              height: dense ? 36 : 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withValues(alpha: 0.18),
                    color.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_kindIcon(), color: color, size: dense ? 18 : 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _kindLabel(),
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.1,
                    ),
                  ),
                  if (dateText.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: AppColors.textHint,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            dateText,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textHint,
                              fontSize: 11.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if ((entry.rejectionReason ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 12,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              entry.rejectionReason!,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.error,
                                fontStyle: FontStyle.italic,
                                fontSize: 11,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (amountStr.isNotEmpty)
                  Text(
                    amountStr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: color,
                    ),
                  ),
                if (showStatus) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusPalette.bg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      entry.status!,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: statusPalette.fg,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(width: 4),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Icon(Icons.chevron_right_rounded,
                  color: AppColors.textHint, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Collapsed-by-default card for a single subject group. Header shows a quick
/// overview (subject + transaction count + last activity date). When expanded,
/// the body lists up to [previewLimit] most recent entries; if the group has
/// more, a "Show More" button is rendered which invokes [onShowMore].
class ActivityGroupCard extends StatefulWidget {
  const ActivityGroupCard({
    super.key,
    required this.group,
    required this.previewLimit,
    required this.onShowMore,
    this.accentColor = AppColors.primary,
    this.initiallyExpanded = false,
  });

  final ActivityGroup group;
  final int previewLimit;
  final VoidCallback onShowMore;
  final Color accentColor;
  final bool initiallyExpanded;

  @override
  State<ActivityGroupCard> createState() => _ActivityGroupCardState();
}

class _ActivityGroupCardState extends State<ActivityGroupCard>
    with SingleTickerProviderStateMixin {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final preview = widget.group.entries.take(widget.previewLimit).toList();
    final hasMore = widget.group.entries.length > widget.previewLimit;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDEFF3)),
        boxShadow: [
          BoxShadow(
            color: widget.accentColor.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Vertical accent strip.
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          widget.accentColor,
                          widget.accentColor.withValues(alpha: 0.5),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  widget.accentColor,
                                  widget.accentColor.withValues(alpha: 0.7),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(11),
                              boxShadow: [
                                BoxShadow(
                                  color: widget.accentColor
                                      .withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.school_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.group.subject.isEmpty
                                      ? '—'
                                      : widget.group.subject,
                                  style: AppTextStyles.bodyLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                _CompactSubline(
                                  instructor: widget.group.instructor,
                                  lastDate: widget.group.lastDateFormatted,
                                  breakdown: widget.group.kindBreakdown,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _CountBadge(
                            count: widget.group.count,
                            color: widget.accentColor,
                          ),
                          const SizedBox(width: 2),
                          AnimatedRotation(
                            turns: _expanded ? 0.5 : 0,
                            duration: const Duration(milliseconds: 220),
                            child: const Icon(
                              Icons.expand_more_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: _expanded
                ? Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFFAFBFC),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Divider(height: 1, color: Color(0xFFEDEFF3)),
                        ...List.generate(preview.length, (i) {
                          return Column(
                            children: [
                              ActivityEntryTile(entry: preview[i]),
                              if (i != preview.length - 1)
                                const Divider(
                                  height: 1,
                                  color: Color(0xFFF1F3F6),
                                  indent: 60,
                                  endIndent: 16,
                                ),
                            ],
                          );
                        }),
                        if (hasMore)
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(12, 4, 12, 10),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: widget.onShowMore,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  'Show More (${widget.group.count - widget.previewLimit})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: widget.accentColor,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 6),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // Per-kind icon mapping (used by the compact subline).
  static IconData _iconForKind(ActivityKind k) {
    switch (k) {
      case ActivityKind.attendance:
        return Icons.event_available_rounded;
      case ActivityKind.attendanceRequest:
        return Icons.fact_check_rounded;
      case ActivityKind.wallet:
        return Icons.account_balance_wallet_rounded;
      case ActivityKind.walletRequest:
        return Icons.savings_rounded;
      case ActivityKind.paymentRequest:
        return Icons.receipt_long_rounded;
    }
  }

  static Color _colorForKind(ActivityKind k) {
    switch (k) {
      case ActivityKind.attendance:
        return AppColors.success;
      case ActivityKind.attendanceRequest:
        return AppColors.warning;
      case ActivityKind.wallet:
        return AppColors.primary;
      case ActivityKind.walletRequest:
        return AppColors.accent;
      case ActivityKind.paymentRequest:
        return AppColors.primaryLight;
    }
  }
}

/// Single-line subtitle for the collapsed group card. Shows
///   instructor · date · ✓N 💰N 📋N
/// where the per-kind mini-chips appear only when the group mixes kinds.
class _CompactSubline extends StatelessWidget {
  const _CompactSubline({
    required this.instructor,
    required this.lastDate,
    required this.breakdown,
  });

  final String instructor;
  final String lastDate;
  final Map<ActivityKind, int> breakdown;

  @override
  Widget build(BuildContext context) {
    final segs = <Widget>[];
    if (instructor.isNotEmpty) {
      segs.add(_text(instructor));
    }
    if (lastDate.isNotEmpty) {
      if (segs.isNotEmpty) segs.add(_dot());
      segs.add(Icon(Icons.schedule_rounded,
          size: 11, color: AppColors.textHint));
      segs.add(const SizedBox(width: 3));
      segs.add(_text(lastDate));
    }

    final kindChips = <Widget>[];
    if (breakdown.length > 1) {
      final entries = breakdown.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final e in entries) {
        kindChips.add(_MiniKindChip(
          icon: _ActivityGroupCardState._iconForKind(e.key),
          color: _ActivityGroupCardState._colorForKind(e.key),
          count: e.value,
        ));
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: segs,
          ),
        ),
        if (kindChips.isNotEmpty) ...[
          const SizedBox(width: 8),
          ...List.generate(kindChips.length, (i) {
            return Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
              child: kindChips[i],
            );
          }),
        ],
      ],
    );
  }

  Widget _dot() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Text(
          '·',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textHint,
            fontSize: 12,
          ),
        ),
      );

  Widget _text(String s) => Flexible(
        child: Text(
          s,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      );
}

/// Compact rounded badge showing a tiny icon + count for a single kind.
class _MiniKindChip extends StatelessWidget {
  const _MiniKindChip({
    required this.icon,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: AppTextStyles.bodySmall.copyWith(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count',
        style: AppTextStyles.bodySmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Section header used at the top of the activity list screens. Provides
/// quick context (icon + title + small subtitle) without repeating the page
/// title or doubling up on counts that already live on each card.
class ScreenIntroHeader extends StatelessWidget {
  const ScreenIntroHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 0.6),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
