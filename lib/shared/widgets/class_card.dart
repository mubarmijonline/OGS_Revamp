import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../models/class_model.dart';
import 'status_badge.dart';

/// Summary card for class listings; used in Home + Registration
class ClassCard extends StatelessWidget {
  final ClassModel classData;
  final VoidCallback? onTap;
  final bool showStatus;
  final Widget? trailing;

  /// Attendance request status for color-coding the card.
  /// Values: 'Pending', 'Approved', 'Rejected', or null (no request / default).
  final String? attendanceStatus;

  const ClassCard({
    super.key,
    required this.classData,
    this.onTap,
    this.showStatus = false,
    this.trailing,
    this.attendanceStatus,
  });

  /// Resolve gradient and accent color based on attendance status and class attendance status.
  _StatusStyle get _statusStyle {
    // First check the class-level attendance_status from backend
    final classStatus = classData.attendanceStatus.toLowerCase();
    if (classStatus == 'passed') {
      return _StatusStyle(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF616161), Color(0xFF9E9E9E)],
        ),
        borderColor: const Color(0xFF9E9E9E),
        glowColor: const Color(0x339E9E9E),
      );
    }
    if (classStatus == 'upcoming') {
      return _StatusStyle(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0277BD), Color(0xFF039BE5)],
        ),
        borderColor: const Color(0xFF039BE5),
        glowColor: const Color(0x33039BE5),
      );
    }

    // For active classes, use request-level attendance status
    switch (attendanceStatus?.toLowerCase()) {
      case 'pending':
      case 'approved - pending confirmation':
        return _StatusStyle(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE65100), Color(0xFFF57C00)],
          ),
          borderColor: const Color(0xFFF57C00),
          glowColor: const Color(0x33F57C00),
        );
      case 'approved':
      case 'accepted':
      case 'confirmed':
        return _StatusStyle(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
          ),
          borderColor: const Color(0xFF2E7D32),
          glowColor: const Color(0x332E7D32),
        );
      default:
        return _StatusStyle(
          gradient: AppColors.primaryGradient,
          borderColor: Colors.transparent,
          glowColor: AppColors.shadow,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle;
    final hasStatus = attendanceStatus != null &&
        attendanceStatus!.isNotEmpty;
    final classStatus = classData.attendanceStatus.toLowerCase();
    final hasClassStatus = classStatus == 'passed' || classStatus == 'upcoming';
    final hasBorder = hasStatus || hasClassStatus;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 280,
        margin: const EdgeInsets.only(right: 12, bottom: 4),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: hasBorder
              ? Border.all(color: style.borderColor.withValues(alpha: 0.5), width: 1.5)
              : null,
          boxShadow: [
            BoxShadow(
              color: style.glowColor,
              blurRadius: hasBorder ? 16 : 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with gradient
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: style.gradient,
                borderRadius: hasBorder
                    ? const BorderRadius.vertical(top: Radius.circular(14.5))
                    : const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          classData.effectiveDisplayName,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.textOnPrimary,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showStatus && classData.requestStatus != null)
                        StatusBadge.fromStatus(classData.requestStatus),
                      // Show class attendance status badge (passed / upcoming)
                      if (hasClassStatus && !hasStatus)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                classStatus == 'passed'
                                    ? Icons.history_rounded
                                    : Icons.schedule_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                classStatus == 'passed' ? 'Passed' : 'Upcoming',
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (hasStatus)
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              attendanceStatus!.toLowerCase() == 'approved - pending confirmation'
                                  ? 'Pending Confirmation'
                                  : attendanceStatus!,
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.person_outline_rounded,
                          size: 13,
                          color: AppColors.textOnPrimary
                              .withValues(alpha: 0.7)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          classData.drName,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textOnPrimary
                                .withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Body
            Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  // Info rows — education system + date/time side by side
                  Row(
                    children: [
                      // Education system
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.school_rounded,
                                size: 14,
                                color: AppColors.textSecondary),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                classData.educationalSystem,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Group if available
                      if (classData.classGroup.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            classData.classGroup,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Date row
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded,
                          size: 13,
                          color: AppColors.accent.withValues(alpha: 0.8)),
                      const SizedBox(width: 5),
                      Text(
                        _formatDateOnly(),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textPrimary
                              .withValues(alpha: 0.7),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),

                  // Start time / End time / Room / Session price row
                  if (classData.startTime.isNotEmpty ||
                      classData.endTime.isNotEmpty ||
                      classData.appointmentRoom.isNotEmpty ||
                      classData.tempSessionPrice != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (classData.startTime.isNotEmpty)
                          _buildInfoChip(
                            icon: Icons.login_rounded,
                            label: classData.startTime,
                            color: const Color(0xFF2E7D32),
                          ),
                        if (classData.endTime.isNotEmpty)
                          _buildInfoChip(
                            icon: Icons.logout_rounded,
                            label: classData.endTime,
                            color: const Color(0xFFE65100),
                          ),
                        if (classData.appointmentRoom.isNotEmpty)
                          _buildInfoChip(
                            icon: Icons.meeting_room_outlined,
                            label: _formatRoomLabel(classData.appointmentRoom),
                            color: AppColors.primary,
                          ),                        if (classData.tempSessionPrice != null)
                          _buildSessionPriceChip(),
                      ],
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Divider
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Divider(
                      height: 1,
                      color: AppColors.divider.withValues(alpha: 0.5),
                    ),
                  ),

                  // Fees row — hidden when session price chip is already shown
                  if (classData.tempSessionPrice == null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                                  classData.feesDisplay,
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.accentDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                        ),
                        if (trailing != null) trailing!,
                      ],
                    ),

                  // Approved instruction
                  if (attendanceStatus?.toLowerCase() == 'approved' ||
                      attendanceStatus?.toLowerCase() == 'accepted') ...[                    
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.touch_app_rounded,
                            size: 13, color: const Color(0xFF2E7D32)),
                        const SizedBox(width: 4),
                        Text(
                          'Tap to view receipt',
                          style: AppTextStyles.caption.copyWith(
                            color: const Color(0xFF2E7D32),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Passed hint
                  if (classStatus == 'passed') ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.block_rounded,
                            size: 13, color: Color(0xFF9E9E9E)),
                        const SizedBox(width: 4),
                        Text(
                          classData.startTime.isNotEmpty
                              ? 'Closed at ${_adjustTime(classData.startTime, 40)}'
                              : 'Attendance time has passed',
                          style: AppTextStyles.caption.copyWith(
                            color: const Color(0xFF757575),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Upcoming hint
                  if (classStatus == 'upcoming') ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 13, color: Color(0xFF039BE5)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            classData.startTime.isNotEmpty
                                ? 'Opens at ${_adjustTime(classData.startTime, -40)}'
                                : 'Coming up soon',
                            style: AppTextStyles.caption.copyWith(
                              color: const Color(0xFF0277BD),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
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
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildSessionPriceChip() {
    final isDiscount = classData.classFees > classData.tempSessionPrice!;
    const color = Color(0xFF6A1B9A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.payments_outlined, size: 12, color: color),
          const SizedBox(width: 3),
          if (isDiscount) ...[
            Text(
              'EGP ${classData.classFees}',
              style: AppTextStyles.caption.copyWith(
                color: color.withValues(alpha: 0.6),
                fontSize: 10,
                fontWeight: FontWeight.w500,
                decoration: TextDecoration.lineThrough,
                decorationColor: color.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            'EGP ${classData.tempSessionPrice}',
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _formatRoomLabel(String room) {
    final trimmed = room.trim();
    if (trimmed.isEmpty) return trimmed;
    // If room is purely numeric, prefix with "Room "
    if (RegExp(r'^\d+$').hasMatch(trimmed)) return 'Room $trimmed';
    return trimmed;
  }

  String _formatDateOnly() {
    final date = classData.appointmentDate.isNotEmpty
        ? classData.appointmentDate
        : classData.date;
    if (date.isEmpty) return 'No date';
    return date;
  }

  /// Parse a time string (e.g. "10:00 AM", "10:00", "2:30 PM") and adjust by [deltaMinutes].
  String _adjustTime(String timeStr, int deltaMinutes) {
    try {
      final cleaned = timeStr.trim().toUpperCase();
      final amPmMatch = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)').firstMatch(cleaned);
      int hour;
      int minute;

      if (amPmMatch != null) {
        hour = int.parse(amPmMatch.group(1)!);
        minute = int.parse(amPmMatch.group(2)!);
        final period = amPmMatch.group(3)!;
        if (period == 'PM' && hour != 12) hour += 12;
        if (period == 'AM' && hour == 12) hour = 0;
      } else {
        final parts = cleaned.split(':');
        if (parts.length < 2) return timeStr;
        hour = int.parse(parts[0]);
        minute = int.parse(parts[1]);
      }

      final total = hour * 60 + minute + deltaMinutes;
      final adjHour = ((total % 1440) + 1440) % 1440 ~/ 60;
      final adjMin = ((total % 1440) + 1440) % 1440 % 60;

      // Format in 12-hour with AM/PM
      final displayHour = adjHour == 0 ? 12 : (adjHour > 12 ? adjHour - 12 : adjHour);
      final displayPeriod = adjHour < 12 ? 'AM' : 'PM';
      return '${displayHour.toString()}:${adjMin.toString().padLeft(2, '0')} $displayPeriod';
    } catch (_) {
      return timeStr;
    }
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Internal helper holding status-driven visual properties.
class _StatusStyle {
  final LinearGradient gradient;
  final Color borderColor;
  final Color glowColor;

  const _StatusStyle({
    required this.gradient,
    required this.borderColor,
    required this.glowColor,
  });
}
