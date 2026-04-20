import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Progress indicator for multi-step forms
class StepIndicator extends StatelessWidget {
  final int totalSteps;
  final int currentStep;
  final List<String>? labels;

  const StepIndicator({
    super.key,
    required this.totalSteps,
    required this.currentStep,
    this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(totalSteps * 2 - 1, (index) {
          if (index.isOdd) {
            // Connector line
            final stepIndex = index ~/ 2;
            final isCompleted = stepIndex < currentStep;
            return Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: isCompleted ? AppColors.accent : AppColors.divider,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            );
          }

          // Step circle
          final stepIndex = index ~/ 2;
          final isCurrent = stepIndex == currentStep;
          final isCompleted = stepIndex < currentStep;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: isCurrent ? 36 : 28,
                height: isCurrent ? 36 : 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? AppColors.accent
                      : isCurrent
                          ? AppColors.primary
                          : AppColors.background,
                  border: Border.all(
                    color: isCompleted || isCurrent
                        ? Colors.transparent
                        : AppColors.divider,
                    width: 2,
                  ),
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ]
                      : null,
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : Text(
                          '${stepIndex + 1}',
                          style: TextStyle(
                            fontSize: isCurrent ? 14 : 12,
                            fontWeight: FontWeight.w600,
                            color: isCurrent
                                ? AppColors.textOnPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                ),
              ),
              if (labels != null && stepIndex < labels!.length) ...[
                const SizedBox(height: 4),
                Text(
                  labels![stepIndex],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight:
                        isCurrent ? FontWeight.w600 : FontWeight.w400,
                    color: isCurrent || isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }
}
