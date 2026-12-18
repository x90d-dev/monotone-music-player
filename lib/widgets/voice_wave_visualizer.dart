import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class VoiceWaveVisualizer extends StatefulWidget {
  final bool active;
  final double intensity;

  const VoiceWaveVisualizer({
    super.key,
    required this.active,
    this.intensity = 1.0,
  });

  @override
  State<VoiceWaveVisualizer> createState() => _VoiceWaveVisualizerState();
}

class _VoiceWaveVisualizerState extends State<VoiceWaveVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(double.infinity, 170),
          painter: _VoiceWavePainter(
            phase: _controller.value * 2 * pi,
            active: widget.active,
            intensity: widget.intensity,
          ),
        );
      },
    );
  }
}

class _VoiceWavePainter extends CustomPainter {
  final double phase;
  final bool active;
  final double intensity;

  _VoiceWavePainter({
    required this.phase,
    required this.active,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final ampBase = (active ? 46.0 : 12.0) * intensity;

    final axisPaint = Paint()
      ..color = Colors.white.withAlpha(14)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(12, midY), Offset(size.width - 12, midY), axisPaint);

    const layers = 6;
    for (int layer = 0; layer < layers; layer++) {
      final t = layer / (layers - 1);
      final isCore = layer == 2 || layer == 3;
      final alpha = active
          ? (isCore ? 210 : (80 + (1 - (t - 0.5).abs() * 2) * 90).round())
          : (isCore ? 85 : 32);

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isCore ? 1.8 : 0.9
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(
          MonotonTheme.copper,
          MonotonTheme.cream,
          t * 0.72,
        )!.withAlpha(alpha);

      final path = Path();
      final freq = 2.0 + layer * 0.28;
      final phaseShift = phase + layer * 0.52;
      final mod = 0.6 + 0.4 * sin(phase * 1.0 + layer * 0.85);

      for (double x = 0; x <= size.width; x += 2.5) {
        final norm = x / size.width;
        final envelope = pow(sin(norm * pi), 2.1).toDouble();
        final harmonic = sin(norm * freq * 2 * pi + phaseShift) * 0.78 +
            sin(norm * (freq * 1.85) * 2 * pi - phaseShift * 0.6) * 0.22;
        final y = midY + harmonic * ampBase * envelope * mod;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceWavePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.intensity != intensity;
  }
}
