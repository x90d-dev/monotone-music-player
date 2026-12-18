import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class WaveformSeekbar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final int seed;

  const WaveformSeekbar({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
    this.seed = 42,
  });

  @override
  State<WaveformSeekbar> createState() => _WaveformSeekbarState();
}

class _WaveformSeekbarState extends State<WaveformSeekbar> {
  double? _dragRatio;

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds.clamp(1, 1 << 30);
    final actualProgress = (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final progress = _dragRatio ?? actualProgress;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _seekFromDx(details.localPosition.dx, commit: true),
      onHorizontalDragStart: (details) => _seekFromDx(details.localPosition.dx, commit: false),
      onHorizontalDragUpdate: (details) => _seekFromDx(details.localPosition.dx, commit: false),
      onHorizontalDragEnd: (_) {
        if (_dragRatio != null) {
          final targetMs = (widget.duration.inMilliseconds * _dragRatio!).round();
          widget.onSeek(Duration(milliseconds: targetMs));
          setState(() => _dragRatio = null);
        }
      },
      onHorizontalDragCancel: () => setState(() => _dragRatio = null),
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: CustomPaint(
          painter: _WaveformPainter(
            progress: progress,
            seed: widget.seed,
            dragging: _dragRatio != null,
          ),
        ),
      ),
    );
  }

  void _seekFromDx(double dx, {required bool commit}) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || box.size.width <= 0) return;
    final ratio = (dx / box.size.width).clamp(0.0, 1.0);
    if (commit) {
      final targetMs = (widget.duration.inMilliseconds * ratio).round();
      widget.onSeek(Duration(milliseconds: targetMs));
      setState(() => _dragRatio = null);
    } else {
      setState(() => _dragRatio = ratio);
    }
  }
}

class _WaveformPainter extends CustomPainter {
  final double progress;
  final int seed;
  final bool dragging;

  _WaveformPainter({
    required this.progress,
    required this.seed,
    required this.dragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 58;
    final rng = Random(seed);
    final step = size.width / barCount;
    final barWidth = (step * 0.46).clamp(2.0, 3.6);
    final midY = size.height / 2;

    final activeShader = const LinearGradient(
      colors: [MonotonTheme.copper, MonotonTheme.copperSoft],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final activePaint = Paint()
      ..shader = activeShader
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barWidth;

    final inactivePaint = Paint()
      ..color = Colors.white.withAlpha(36)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barWidth;

    for (int i = 0; i < barCount; i++) {
      final norm = i / (barCount - 1);
      final envelope = sin(norm * pi);
      final amp = (0.18 + rng.nextDouble() * 0.82) * (0.42 + 0.58 * envelope);
      final halfH = (amp * size.height * 0.42).clamp(2.5, size.height * 0.45);
      final x = i * step + step / 2;
      final isPlayed = norm <= progress;
      canvas.drawLine(
        Offset(x, midY - halfH),
        Offset(x, midY + halfH),
        isPlayed ? activePaint : inactivePaint,
      );
    }

    final headX = (progress * size.width).clamp(2.0, size.width - 2.0);
    final headHalf = dragging ? size.height * 0.48 : size.height * 0.40;
    final headPaint = Paint()
      ..color = MonotonTheme.cream
      ..strokeWidth = dragging ? 2.4 : 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(headX, midY - headHalf),
      Offset(headX, midY + headHalf),
      headPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.seed != seed ||
        oldDelegate.dragging != dragging;
  }
}
