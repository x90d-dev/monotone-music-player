import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class RadialSpectrumRing extends StatefulWidget {
  final bool playing;
  final int seed;
  final double size;
  final Widget child;

  const RadialSpectrumRing({
    super.key,
    required this.playing,
    required this.size,
    required this.child,
    this.seed = 17,
  });

  @override
  State<RadialSpectrumRing> createState() => _RadialSpectrumRingState();
}

class _RadialSpectrumRingState extends State<RadialSpectrumRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.playing) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RadialSpectrumRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.playing && _controller.isAnimating) {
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
    final innerSize = widget.size * 0.70;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _RadialSpectrumPainter(
                  phase: _controller.value * 2 * pi,
                  playing: widget.playing,
                  seed: widget.seed,
                ),
              );
            },
          ),
          Container(
            width: innerSize,
            height: innerSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(140),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: MonotonTheme.copper.withAlpha(widget.playing ? 45 : 18),
                  blurRadius: 34,
                ),
              ],
            ),
            child: ClipOval(child: widget.child),
          ),
        ],
      ),
    );
  }
}

class _RadialSpectrumPainter extends CustomPainter {
  final double phase;
  final bool playing;
  final int seed;

  _RadialSpectrumPainter({
    required this.phase,
    required this.playing,
    required this.seed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.width * 0.375;
    final maxBar = size.width * 0.11;
    const barCount = 72;

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = MonotonTheme.copper.withAlpha(75);
    canvas.drawCircle(center, baseR - 2.5, ringPaint);

    final rng = Random(seed);
    final barPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width / 128).clamp(1.8, 2.8);

    for (int i = 0; i < barCount; i++) {
      final norm = i / barCount;
      final angle = norm * 2 * pi - pi / 2;
      final staticShape = 0.25 + rng.nextDouble() * 0.75;
      final wave = playing
          ? (0.35 +
              0.40 * ((sin(phase + norm * 12 * pi) + 1) * 0.5) +
              0.25 * ((cos(phase * 2 - norm * 8 * pi) + 1) * 0.5))
          : 0.24;

      final barLen = (maxBar * staticShape * wave).clamp(4.0, maxBar);
      final p1 = Offset(
        center.dx + cos(angle) * baseR,
        center.dy + sin(angle) * baseR,
      );
      final p2 = Offset(
        center.dx + cos(angle) * (baseR + barLen),
        center.dy + sin(angle) * (baseR + barLen),
      );

      final t = (sin(angle * 2) + 1) * 0.5;
      final color = Color.lerp(
        MonotonTheme.copper,
        t > 0.7 ? MonotonTheme.spectrumRose : MonotonTheme.copperSoft,
        t * 0.55,
      )!
          .withAlpha(playing ? 220 : 120);

      barPaint.color = color;
      canvas.drawLine(p1, p2, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadialSpectrumPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.playing != playing ||
        oldDelegate.seed != seed;
  }
}
