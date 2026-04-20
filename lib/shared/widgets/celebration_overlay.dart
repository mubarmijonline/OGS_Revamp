import 'dart:math';
import 'package:flutter/material.dart';

/// A full-screen confetti / celebration overlay that auto-dismisses.
/// Shows colourful particles falling from the top for [duration].
class CelebrationOverlay extends StatefulWidget {
  final Duration duration;
  final VoidCallback? onComplete;

  const CelebrationOverlay({
    super.key,
    this.duration = const Duration(seconds: 3),
    this.onComplete,
  });

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;
  final _random = Random();

  static const _particleCount = 80;
  static const List<Color> _colors = [
    Color(0xFFC9A84C), // accent gold
    Color(0xFF19B374), // success green
    Color(0xFF105DFB), // primary blue
    Color(0xFFEE8B60), // tertiary orange
    Color(0xFF8AC7FF), // secondary light blue
    Color(0xFFE53935), // red
    Color(0xFFFFC107), // amber
  ];

  @override
  void initState() {
    super.initState();
    _particles = List.generate(_particleCount, (_) => _generateParticle());
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )
      ..addListener(() => setState(() {}))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete?.call();
        }
      })
      ..forward();
  }

  _Particle _generateParticle() {
    return _Particle(
      x: _random.nextDouble(),
      delay: _random.nextDouble() * 0.4,
      speed: 0.3 + _random.nextDouble() * 0.7,
      size: 4.0 + _random.nextDouble() * 8.0,
      color: _colors[_random.nextInt(_colors.length)],
      drift: (_random.nextDouble() - 0.5) * 0.3,
      rotation: _random.nextDouble() * 2 * pi,
      rotationSpeed: (_random.nextDouble() - 0.5) * 6,
      shape: _random.nextInt(3), // 0=circle, 1=rect, 2=star
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _controller.value;
    // Fade out in the last 30%
    final opacity = t > 0.7 ? (1.0 - (t - 0.7) / 0.3) : 1.0;

    return IgnorePointer(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: CustomPaint(
          size: MediaQuery.of(context).size,
          painter: _ConfettiPainter(
            particles: _particles,
            progress: t,
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double x;
  final double delay;
  final double speed;
  final double size;
  final Color color;
  final double drift;
  final double rotation;
  final double rotationSpeed;
  final int shape; // 0=circle, 1=rect, 2=diamond

  _Particle({
    required this.x,
    required this.delay,
    required this.speed,
    required this.size,
    required this.color,
    required this.drift,
    required this.rotation,
    required this.rotationSpeed,
    required this.shape,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final adjustedProgress = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (adjustedProgress <= 0) continue;

      final x = (p.x + p.drift * adjustedProgress) * size.width;
      final y = -p.size + adjustedProgress * (size.height + p.size * 2) * p.speed;
      if (y > size.height + p.size) continue;

      final paint = Paint()..color = p.color;
      final angle = p.rotation + p.rotationSpeed * adjustedProgress;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);

      switch (p.shape) {
        case 0: // circle
          canvas.drawCircle(Offset.zero, p.size / 2, paint);
          break;
        case 1: // rectangle
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
            paint,
          );
          break;
        default: // diamond
          final path = Path()
            ..moveTo(0, -p.size / 2)
            ..lineTo(p.size / 3, 0)
            ..lineTo(0, p.size / 2)
            ..lineTo(-p.size / 3, 0)
            ..close();
          canvas.drawPath(path, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
