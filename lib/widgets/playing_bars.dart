import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/monoton_theme.dart';

class PlayingBars extends StatefulWidget {
  final bool active;
  final int barCount;
  final double height;
  final double barWidth;
  final double spacing;
  final Color color;

  const PlayingBars({
    super.key,
    required this.active,
    this.barCount = 3,
    this.height = 14,
    this.barWidth = 2.4,
    this.spacing = 2.2,
    this.color = MonotonTheme.copper,
  });

  @override
  State<PlayingBars> createState() => _PlayingBarsState();
}

class _PlayingBarsState extends State<PlayingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.active) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PlayingBars oldWidget) {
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value * 2 * pi;
        return SizedBox(
          height: widget.height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(widget.barCount, (i) {
              final phase = i * 1.15;
              final factor = widget.active
                  ? (0.24 + 0.76 * ((sin(t + phase) + 1) * 0.5))
                  : 0.28 + (i % 2) * 0.14;
              return Container(
                width: widget.barWidth,
                height: (widget.height * factor).clamp(2.5, widget.height),
                margin: EdgeInsets.only(
                  right: i == widget.barCount - 1 ? 0 : widget.spacing,
                ),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.barWidth),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
