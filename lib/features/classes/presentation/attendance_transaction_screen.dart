import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Attendance Transaction screen — display-only receipt with 13 params + QR code.
/// No API call — all data is passed from the caller.
class AttendanceTransactionScreen extends StatelessWidget {
  final int attendanceId;
  final int attendanceRequestId;
  final String nameSubject;
  final num moneyPaid;
  final num totalMoneyPaid;
  final String educationalSystem;
  final String date;
  final String time;
  final String addedBy;
  final num expenses;
  final String paymentType;
  final String classGroup;
  final String instructorName;
  final String paymentMethod;
  final String currency;
  final int studentId;
  final num classFees;

  const AttendanceTransactionScreen({
    super.key,
    required this.attendanceId,
    this.attendanceRequestId = 0,
    required this.nameSubject,
    required this.moneyPaid,
    this.totalMoneyPaid = 0,
    required this.educationalSystem,
    required this.date,
    required this.time,
    required this.addedBy,
    required this.expenses,
    required this.paymentType,
    required this.classGroup,
    required this.instructorName,
    required this.paymentMethod,
    required this.currency,
    required this.studentId,
    this.classFees = 0,
  });

  @override
  Widget build(BuildContext context) {
    final qrData = '${attendanceRequestId}__$studentId';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Attendance — $nameSubject',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _buildReceiptCard(qrData),
      ),
    );
  }

  Widget _buildReceiptCard(String qrData) {
    return Column(
      children: [
        // ── QR Card (top) ──
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, Color(0xFF163D6B)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: BarcodeWidget(
                  barcode: Barcode.qrCode(),
                  data: qrData,
                  width: 130,
                  height: 130,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Receipt #$attendanceId',
                style: AppTextStyles.titleLarge.copyWith(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$date  ·  $time',
                style: AppTextStyles.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 400.ms),

        const SizedBox(height: 16),

        // ── Details Card ──
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Class info section
                Text(
                  nameSubject,
                  style: AppTextStyles.titleLarge.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  instructorName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Payment details
                if (classFees > 0)
                  _detailRow('Session Price', '$classFees $currency'),
                _detailRow('Money Paid', '$moneyPaid $currency'),
                if (totalMoneyPaid > 0 && totalMoneyPaid != moneyPaid)
                  _detailRow('Total Money Paid', '$totalMoneyPaid $currency'),
                _detailRow('Expenses', '$expenses $currency'),

                // Total highlight
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        '${(moneyPaid.toDouble() + expenses.toDouble()).toStringAsFixed(0)} $currency',
                        style: AppTextStyles.titleLarge.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Info rows
                _detailRow('Educational System', educationalSystem),
                _detailRow('Date', date),
                _detailRow('Time', time),
                _detailRow('Added By', addedBy),
                _detailRow('Payment Type', paymentType),
                _detailRow('Class Group', classGroup.isNotEmpty ? classGroup : '-'),
                _detailRow('Payment Method', paymentMethod),
                _detailRow('Currency', currency),
              ],
            ),
          ),
        ).animate()
            .fadeIn(duration: 400.ms, delay: 100.ms),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
