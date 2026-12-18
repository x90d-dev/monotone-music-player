import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class SpectrumBarsVisualizer extends StatefulWidget {
  final bool active;
  final double height;
  final int barCount;
  final int seed;

  const SpectrumBarsVisualizer({
    super.key,
    required this.active,
    this.height = 112,
    this.barCount = 44,
    this.seed = 21,
  });

  @override
  State<SpectrumBarsVisualizer> createState() => _SpectrumBarsVisualizerState();
}

class _SpectrumBarsVisualizerState extends State<SpectrumBarsVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (widget.active) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant SpectrumBarsVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _SpectrumBarsPainter(
              phase: _controller.value * 2 * pi,
              active: widget.active,
              barCount: widget.barCount,
              seed: widget.seed,
            ),
          );
        },
      ),
    );
  }
}

class _SpectrumBarsPainter extends CustomPainter {
  final double phase;
  final bool active;
  final int barCount;
  final int seed;

  _SpectrumBarsPainter({
    required this.phase,
    required this.active,
    required this.barCount,
    required this.seed,
  });

  Color _colorAt(double norm) {
    if (norm < 0.35) {
      return Color.lerp(MonotonTheme.copper, MonotonTheme.spectrumRose, norm / 0.35)!;
    } else if (norm < 0.68) {
      return Color.lerp(
        MonotonTheme.spectrumRose,
        MonotonTheme.copperSoft,
        (norm - 0.35) / 0.33,
      )!;
    } else {
      return Color.lerp(
        MonotonTheme.spectrumViolet,
        MonotonTheme.spectrumSky,
        (norm - 0.68) / 0.32,
      )!;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(seed);
    final step = size.width / barCount;
    final barW = (step * 0.56).clamp(2.2, 5.2);
    final baselineY = size.height - 6;

    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      Paint()
        ..color = Colors.white.withAlpha(18)
        ..strokeWidth = 1,
    );

    for (int i = 0; i < barCount; i++) {
      final norm = i / (barCount - 1);
      final env = 0.45 + 0.55 * sin(norm * pi);
      final base = 0.25 + rng.nextDouble() * 0.75;
      final motion = active
          ? (0.28 +
              0.44 * ((sin(phase * 1.0 + i * 0.45) + 1) * 0.5) +
              0.28 * ((cos(phase * 2.0 - i * 0.31) + 1) * 0.5))
          : 0.20;

      final barH = (size.height * 0.84 * env * base * motion).clamp(4.0, size.height - 10);
      final x = i * step + (step - barW) / 2;
      final c = _colorAt(norm);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baselineY - barH, barW, barH),
        const Radius.circular(3),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c, c.withAlpha(90)],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumBarsPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.seed != seed;
  }
}
