import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class RotaryKnob extends StatelessWidget {
  final String title;
  final String valueLabel;
  final double value;
  final ValueChanged<double> onChanged;
  final String? leftHint;
  final String? rightHint;

  const RotaryKnob({
    super.key,
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.onChanged,
    this.leftHint,
    this.rightHint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: MonotonTheme.obsidian.withAlpha(155),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MonotonTheme.hairline),
      ),
      child: Column(
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: MonotonTheme.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onVerticalDragUpdate: (details) {
              final next = (value - details.delta.dy / 110.0).clamp(0.0, 1.0);
              onChanged(next);
            },
            onHorizontalDragUpdate: (details) {
              final next = (value + details.delta.dx / 110.0).clamp(0.0, 1.0);
              onChanged(next);
            },
            child: SizedBox(
              width: 82,
              height: 82,
              child: CustomPaint(
                painter: _KnobPainter(value: value.clamp(0.0, 1.0)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            valueLabel,
            style: const TextStyle(
              color: MonotonTheme.copperSoft,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (leftHint != null || rightHint != null) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  leftHint ?? '',
                  style: const TextStyle(
                    color: MonotonTheme.textMuted,
                    fontSize: 9.5,
                  ),
                ),
                Text(
                  rightHint ?? '',
                  style: const TextStyle(
                    color: MonotonTheme.textMuted,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KnobPainter extends CustomPainter {
  final double value;

  _KnobPainter({required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final arcR = size.width * 0.45;
    final knobR = size.width * 0.34;
    const startAngle = pi * 0.75;
    const sweepTotal = pi * 1.50;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withAlpha(24);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: arcR),
      startAngle,
      sweepTotal,
      false,
      trackPaint,
    );

    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..color = MonotonTheme.copper;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: arcR),
      startAngle,
      sweepTotal * value,
      false,
      activePaint,
    );

    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.35),
        radius: 1.0,
        colors: [
          Color(0xFF283044),
          Color(0xFF141822),
          Color(0xFF0C0F16),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: knobR));
    canvas.drawCircle(center, knobR, bodyPaint);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.white.withAlpha(28);
    canvas.drawCircle(center, knobR, rimPaint);

    final notchAngle = startAngle + sweepTotal * value;
    final p1 = Offset(
      center.dx + cos(notchAngle) * (knobR * 0.42),
      center.dy + sin(notchAngle) * (knobR * 0.42),
    );
    final p2 = Offset(
      center.dx + cos(notchAngle) * (knobR * 0.84),
      center.dy + sin(notchAngle) * (knobR * 0.84),
    );
    final notchPaint = Paint()
      ..color = MonotonTheme.copperSoft
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p1, p2, notchPaint);
  }

  @override
  bool shouldRepaint(covariant _KnobPainter oldDelegate) {
    return oldDelegate.value != value;
  }
}
