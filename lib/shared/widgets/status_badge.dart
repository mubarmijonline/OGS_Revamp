import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Colored chip badge for status indicators
enum StatusType { pending, approved, cancelled, rejected, custom }

class StatusBadge extends StatelessWidget {
  final String label;
  final StatusType type;
  final Color? backgroundColor;
  final Color? textColor;

  const StatusBadge({
    super.key,
    required this.label,
    this.type = StatusType.custom,
    this.backgroundColor,
    this.textColor,
  });

  /// Factory constructors for common statuses
  factory StatusBadge.pending({String? label}) => StatusBadge(
        label: label ?? 'Pending',
        type: StatusType.pending,
      );

  factory StatusBadge.approved({String? label}) => StatusBadge(
        label: label ?? 'Approved',
        type: StatusType.approved,
      );

  factory StatusBadge.cancelled({String? label}) => StatusBadge(
        label: label ?? 'Cancelled',
        type: StatusType.cancelled,
      );

  factory StatusBadge.rejected({String? label}) => StatusBadge(
        label: label ?? 'Rejected',
        type: StatusType.rejected,
      );

  /// Create from request_status string
  factory StatusBadge.fromStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'pending':
        return StatusBadge.pending();
      case 'approved':
      case 'accepted':
        return StatusBadge.approved();
      case 'cancelled':
        return StatusBadge.cancelled();
      case 'rejected':
        return StatusBadge.rejected();
      default:
        return StatusBadge(
          label: status ?? 'Unknown',
          type: StatusType.custom,
          backgroundColor: AppColors.infoLight,
          textColor: AppColors.info,
        );
    }
  }

  Color get _backgroundColor {
    if (backgroundColor != null) return backgroundColor!;
    switch (type) {
      case StatusType.pending:
        return AppColors.pendingBg;
      case StatusType.approved:
        return AppColors.approvedBg;
      case StatusType.cancelled:
        return AppColors.cancelledBg;
      case StatusType.rejected:
        return AppColors.rejectedBg;
      case StatusType.custom:
        return AppColors.infoLight;
    }
  }

  Color get _textColor {
    if (textColor != null) return textColor!;
    switch (type) {
      case StatusType.pending:
        return AppColors.pendingText;
      case StatusType.approved:
        return AppColors.approvedText;
      case StatusType.cancelled:
        return AppColors.cancelledText;
      case StatusType.rejected:
        return AppColors.rejectedText;
      case StatusType.custom:
        return AppColors.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: _textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
