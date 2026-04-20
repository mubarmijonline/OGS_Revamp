import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/response_sheet.dart';

/// Rating screen — star rating + review, writes to Firestore `rating` collection
class RatingScreen extends ConsumerStatefulWidget {
  final int classId;
  final int studentId;
  final String subject;
  final String drName;

  const RatingScreen({
    super.key,
    required this.classId,
    required this.studentId,
    this.subject = '',
    this.drName = '',
  });

  @override
  ConsumerState<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends ConsumerState<RatingScreen> {
  double _rating = 0;
  final _reviewController = TextEditingController();
  bool _isLoading = false;
  bool _alreadyRated = false;

  @override
  void initState() {
    super.initState();
    _checkExistingRating();
  }

  Future<void> _checkExistingRating() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('rating')
          .where('class_id', isEqualTo: widget.classId)
          .where('student_id', isEqualTo: widget.studentId)
          .limit(1)
          .get();
      if (mounted && snapshot.docs.isNotEmpty) {
        setState(() => _alreadyRated = true);
      }
    } catch (_) {}
  }

  Future<void> _submitRating() async {
    if (_alreadyRated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have already rated this class'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a rating'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final docRef = FirebaseFirestore.instance.collection('rating').doc();

      await docRef.set({
        'class_id': widget.classId,
        'student_id': widget.studentId,
        'rating_date': FieldValue.serverTimestamp(),
        'review': _reviewController.text.trim(),
        'rating': _rating,
        'id': docRef,
      });

      // Track rating activity
      try {
        final appState = ref.read(appStateProvider);
        await FirestoreCollections.recordActivity(
          studentId: appState.studentID,
          studentName: appState.studentName,
          studentMobile: appState.studentMobile,
          activity: AppConstants.activitySubmitRating,
          classId: widget.classId,
          subject: widget.subject,
        );
      } catch (_) {}

      if (!mounted) return;

      ResponseSheet.show(
        context: context,
        isSuccess: true,
        title: 'Thank You!',
        message: 'Your rating has been submitted successfully.',
        onButtonPressed: () => context.pop(),
      );
    } catch (e) {
      if (mounted) {
        ResponseSheet.show(
          context: context,
          isSuccess: false,
          title: 'Error',
          message: 'Failed to submit rating. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Rate Class'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Star icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.star_rounded,
                size: 44,
                color: AppColors.accent,
              ),
            ).animate().fadeIn(
                  duration: 400.ms,
                  curve: Curves.easeOut,
                ),

            const SizedBox(height: 24),

            Text(
              widget.subject.isNotEmpty
                  ? 'How would you rate ${widget.subject}?'
                  : 'How would you rate this class?',
              style: AppTextStyles.headlineMedium,
              textAlign: TextAlign.center,
            ).animate().fadeIn(delay: 200.ms),

            const SizedBox(height: 8),

            Text(
              widget.drName.isNotEmpty
                  ? 'Instructor: ${widget.drName}'
                  : 'Your feedback helps us improve',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ).animate().fadeIn(delay: 300.ms),

            const SizedBox(height: 32),

            // Rating bar
            RatingBar.builder(
              initialRating: _rating,
              minRating: 1,
              direction: Axis.horizontal,
              allowHalfRating: false,
              itemCount: 5,
              itemPadding: const EdgeInsets.symmetric(horizontal: 6),
              itemSize: 48,
              unratedColor: AppColors.textSecondary.withValues(alpha: 0.2),
              itemBuilder: (context, _) => const Icon(
                Icons.star_rounded,
                color: AppColors.accent,
              ),
              onRatingUpdate: (rating) {
                setState(() => _rating = rating);
              },
            ).animate().fadeIn(delay: 400.ms),

            const SizedBox(height: 8),

            // Rating label
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Text(
                _getRatingLabel(),
                key: ValueKey(_rating),
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.accent,
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Review field
            AppTextField(
              controller: _reviewController,
              label: 'Review (optional)',
              hint: 'Share your experience...',
              maxLines: 4,
              prefixIcon: const Icon(Icons.rate_review_outlined),
            ).animate().fadeIn(delay: 500.ms),

            const SizedBox(height: 32),

            // Submit button
            AppButton(
              label: 'Submit Rating',
              onPressed: _submitRating,
              isLoading: _isLoading,
            ).animate().fadeIn(delay: 600.ms),
          ],
        ),
      ),
    );
  }

  String _getRatingLabel() {
    switch (_rating.toInt()) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent!';
      default:
        return '';
    }
  }
}
