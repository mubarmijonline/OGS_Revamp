import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/celebration_overlay.dart';

/// Attendance Success Screen — animated tick celebration then auto-navigates
/// to home after a short delay so the home data reloads.
class AttSuccessScreen extends ConsumerStatefulWidget {
  final String? subject;
  final String? message;

  const AttSuccessScreen({
    super.key,
    this.subject,
    this.message,
  });

  @override
  ConsumerState<AttSuccessScreen> createState() => _AttSuccessScreenState();
}

class _AttSuccessScreenState extends ConsumerState<AttSuccessScreen>
    with TickerProviderStateMixin {
  late final AnimationController _tickController;
  late final AnimationController _pulseController;
  late final Animation<double> _tickAnimation;
  late final Animation<double> _circleAnimation;
  late final Animation<double> _pulseAnimation;

  bool _showCelebration = false;
  bool _showText = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    // Tick drawing animation
    _tickController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _circleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _tickController,
        curve: const Interval(0, 0.5, curve: Curves.easeOut),
      ),
    );

    _tickAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _tickController,
        curve: const Interval(0.4, 0.8, curve: Curves.easeInOut),
      ),
    );

    // Pulse glow animation
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _startSequence();
  }

  Future<void> _startSequence() async {
    // Step 1: Draw the circle + tick
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    _tickController.forward();

    // Step 2: Show confetti once tick is drawn
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _showCelebration = true);

    // Step 3: Pulse the tick
    _pulseController.repeat(reverse: true);

    // Step 4: Show text
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    setState(() => _showText = true);

    // Step 5: Auto-navigate to home after celebration
    await Future.delayed(const Duration(milliseconds: 3000));
    _goHome();
  }

  void _goHome() {
    if (_navigated || !mounted) return;
    _navigated = true;
    ref.read(homeReloadProvider.notifier).state++;
    context.go(RouteNames.homePage);
  }

  @override
  void dispose() {
    _tickController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: GestureDetector(
        onTap: _goHome,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: [
              // Main content
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Animated tick with circle
                        AnimatedBuilder(
                          animation: Listenable.merge(
                              [_tickController, _pulseController]),
                          builder: (context, _) {
                            final scale = _pulseController.isAnimating
                                ? _pulseAnimation.value
                                : 1.0;
                            return Transform.scale(
                              scale: scale,
                              child: SizedBox(
                                width: 140,
                                height: 140,
                                child: CustomPaint(
                                  painter: _TickPainter(
                                    circleProgress: _circleAnimation.value,
                                    tickProgress: _tickAnimation.value,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 40),

                        // "Attendance Confirmed" title
                        if (_showText) ...[
                          Text(
                            'Attendance Confirmed',
                            style: AppTextStyles.headlineMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 26,
                            ),
                            textAlign: TextAlign.center,
                          )
                              .animate()
                              .fadeIn(duration: 500.ms)
                              .slideY(
                                begin: 0.3,
                                end: 0,
                                duration: 500.ms,
                                curve: Curves.easeOut,
                              ),

                          const SizedBox(height: 14),

                          Text(
                            widget.subject != null
                                ? 'Your attendance for ${widget.subject} has been submitted successfully.'
                                : 'Your attendance request has been submitted successfully.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          )
                              .animate()
                              .fadeIn(
                                  delay: 200.ms, duration: 500.ms)
                              .slideY(
                                begin: 0.2,
                                end: 0,
                                delay: 200.ms,
                                duration: 500.ms,
                                curve: Curves.easeOut,
                              ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Confetti celebration overlay
              if (_showCelebration)
                Positioned.fill(
                  child: CelebrationOverlay(
                    duration: const Duration(seconds: 3),
                    onComplete: () {
                      if (mounted) {
                        setState(() => _showCelebration = false);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter that draws an animated circle outline + checkmark tick.
class _TickPainter extends CustomPainter {
  final double circleProgress;
  final double tickProgress;
  final Color color;

  _TickPainter({
    required this.circleProgress,
    required this.tickProgress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    // Draw filled circle with progress
    if (circleProgress > 0) {
      // Background circle fill (fades in)
      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.12 * circleProgress)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius * circleProgress, fillPaint);

      // Circle outline (draws as arc)
      final circlePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * circleProgress,
        false,
        circlePaint,
      );
    }

    // Draw checkmark tick
    if (tickProgress > 0) {
      final tickPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      // Checkmark points (relative to center)
      final p1 = Offset(size.width * 0.28, size.height * 0.52);
      final p2 = Offset(size.width * 0.44, size.height * 0.66);
      final p3 = Offset(size.width * 0.72, size.height * 0.36);

      final path = Path();

      // First segment: p1 → p2
      final firstSegEnd = tickProgress < 0.5 ? tickProgress * 2 : 1.0;
      final mid1 = Offset.lerp(p1, p2, firstSegEnd)!;
      path.moveTo(p1.dx, p1.dy);
      path.lineTo(mid1.dx, mid1.dy);

      // Second segment: p2 → p3
      if (tickProgress > 0.5) {
        final secondSegEnd = (tickProgress - 0.5) * 2;
        final mid2 = Offset.lerp(p2, p3, secondSegEnd)!;
        path.lineTo(mid2.dx, mid2.dy);
      }

      canvas.drawPath(path, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TickPainter oldDelegate) =>
      circleProgress != oldDelegate.circleProgress ||
      tickProgress != oldDelegate.tickProgress;
}
