import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../data/profile_repository.dart';

/// Choose Student screen — parent accounts select which student to use
class ChooseStudentScreen extends ConsumerStatefulWidget {
  const ChooseStudentScreen({super.key});

  @override
  ConsumerState<ChooseStudentScreen> createState() =>
      _ChooseStudentScreenState();
}

class _ChooseStudentScreenState extends ConsumerState<ChooseStudentScreen> {
  List<Map<String, dynamic>> _students = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _isLoading = true);

    try {
      final appState = ref.read(appStateProvider);
      final profileRepo = ref.read(profileRepositoryProvider);

      final result = await profileRepo.getParentStudents(
        parentMobile: appState.prParentMobile.isNotEmpty
            ? appState.prParentMobile
            : appState.studentMobile,
      );

      if (mounted) {
        setState(() {
          _students = result.data ?? [];
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _selectStudent(Map<String, dynamic> student) {
    final notifier = ref.read(appStateProvider.notifier);

    // Populate AppState with selected student's data
    final name = student['student_name']?.toString() ?? '';
    final mobile = student['student_mobile']?.toString() ?? '';
    final parentMobile = student['parent_mobile']?.toString() ?? '';
    final id =
        student['student_id'] is int
            ? student['student_id'] as int
            : int.tryParse(student['student_id']?.toString() ?? '0') ?? 0;
    final wallet =
        student['wallet_balance'] is int
            ? student['wallet_balance'] as int
            : int.tryParse(student['wallet_balance']?.toString() ?? '0') ?? 0;
    final eduSystem = student['educational_system']?.toString() ?? '';
    final email = student['email']?.toString() ?? '';
    final nameParts = name.split(' ');
    final first = nameParts.isNotEmpty ? nameParts.first[0].toUpperCase() : '';
    final last =
        nameParts.length > 1 ? nameParts.last[0].toUpperCase() : '';

    notifier.setSelectedStudent(
      studentID: id,
      studentName: name,
      studentMobile: mobile,
      walletBalance: wallet,
      educationalsystem: eduSystem,
      email: email,
      firstletter: first,
      lastletter: last,
    );

    // PRD: logginFlag = false, parentmobile from data, studentParentFlag = true
    notifier.setLogginFlag(false);
    notifier.setParentMobile(parentMobile);
    notifier.setStudentParentFlag(true);

    context.go(RouteNames.homePage);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Choose Student'),
        centerTitle: true,
      ),
      body: _isLoading
          ? _buildSkeleton()
          : _students.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No Students Found',
                    subtitle: 'No students linked to this parent account',
                  ),
                )
              : Column(
                  children: [
                    // Logo header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.accent.withValues(alpha: 0.1),
                            ),
                            child: const Icon(
                              Icons.people_outline_rounded,
                              color: AppColors.accent,
                              size: 32,
                            ),
                          ).animate().fadeIn(duration: 300.ms),
                          const SizedBox(height: 12),
                          Text(
                            'Select a Student',
                            style: AppTextStyles.titleLarge.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Choose which student to manage',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: _buildGrid()),
                  ],
                ),
    );
  }

  Widget _buildSkeleton() {
    return const SkeletonLoader(
      itemCount: 4,
      itemHeight: 150,
      padding: EdgeInsets.all(24),
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: _students.length,
      itemBuilder: (context, index) {
        final student = _students[index];
        return _buildStudentCard(student, index);
      },
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student, int index) {
    final name = student['student_name']?.toString() ?? 'Student';
    final nameParts = name.split(' ');
    final initials =
        '${nameParts.isNotEmpty ? nameParts.first[0] : ''}${nameParts.length > 1 ? nameParts.last[0] : ''}'
            .toUpperCase();
    final eduSystem = student['educational_system']?.toString() ?? '';

    return GestureDetector(
      onTap: () => _selectStudent(student),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  initials,
                  style: AppTextStyles.titleLarge.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              style: AppTextStyles.labelLarge,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (eduSystem.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                eduSystem,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 120 * index),
          duration: 400.ms,
        ).scale(
          begin: const Offset(0.9, 0.9),
          end: const Offset(1.0, 1.0),
          delay: Duration(milliseconds: 120 * index),
          duration: 400.ms,
        );
  }
}
