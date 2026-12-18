import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../theme/monoton_theme.dart';
import 'rotary_knob.dart';

class EqualizerSheet extends StatefulWidget {
  const EqualizerSheet({super.key});

  @override
  State<EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<EqualizerSheet> {
  String _activePreset = '';
  String _activeReverb = 'Room';

  static const _bandLabels = ['60', '230', '910', '3.6k', '14k'];
  static const _presets = ['Studio Flat', 'Slowed + Reverb', 'Basshead', 'Nightcore'];
  static const _reverbModes = ['Room', 'Hall', 'Medium', 'Neutral'];

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioEngine>(
      builder: (context, engine, _) {
        final isId = engine.language == 'id';
        final speedNorm = ((engine.speed - 0.50) / 1.00).clamp(0.0, 1.0);

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          decoration: BoxDecoration(
            color: MonotonTheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: Colors.white.withAlpha(22))),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(42),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isId ? 'Equalizer & Audio FX' : 'Equalizer & Audio FX',
                      style: const TextStyle(
                        color: MonotonTheme.cream,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _activePreset = 'Studio Flat';
                          _activeReverb = 'Neutral';
                        });
                        engine.applyEqPreset('Studio Flat');
                        engine.setSpeed(1.0, preset: SpeedPreset.normal);
                        engine.setReverb(false);
                        engine.setBassBoost(false);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: MonotonTheme.copperSoft,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        'Reset',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _presets.map((p) {
                      final active = _activePreset == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _activePreset = p);
                            engine.applyEqPreset(p);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? MonotonTheme.copper
                                  : MonotonTheme.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: active
                                    ? MonotonTheme.copperSoft
                                    : MonotonTheme.hairline,
                              ),
                            ),
                            child: Text(
                              p,
                              style: TextStyle(
                                color: active
                                    ? MonotonTheme.obsidian
                                    : MonotonTheme.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 16),

                Container(
                  height: 186,
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                  decoration: BoxDecoration(
                    color: MonotonTheme.obsidian.withAlpha(170),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: MonotonTheme.hairline),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        bottom: 24,
                        top: 18,
                        child: CustomPaint(
                          painter: _EqCurvePainter(
                            bands: engine.eqBands,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(5, (i) {
                          final val = engine.eqBands[i];
                          return Column(
                            children: [
                              Text(
                                '${val >= 0 ? '+' : ''}${val.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: MonotonTheme.copperSoft,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              Expanded(
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: Colors.transparent,
                                      inactiveTrackColor: Colors.white.withAlpha(24),
                                      thumbColor: MonotonTheme.copperSoft,
                                      trackHeight: 2,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6,
                                      ),
                                    ),
                                    child: Slider(
                                      value: val.clamp(-12.0, 12.0),
                                      min: -12,
                                      max: 12,
                                      onChanged: (v) {
                                        if (_activePreset.isNotEmpty) {
                                          setState(() => _activePreset = '');
                                        }
                                        engine.setEqBand(i, v);
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                '${_bandLabels[i]}Hz',
                                style: const TextStyle(
                                  color: MonotonTheme.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'REVERB',
                      style: TextStyle(
                        color: MonotonTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Switch(
                      value: engine.reverbEnabled,
                      onChanged: engine.setReverb,
                    ),
                  ],
                ),
                Row(
                  children: _reverbModes.map((mode) {
                    final selected = engine.reverbEnabled && _activeReverb == mode;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: mode == _reverbModes.last ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _activeReverb = mode);
                            engine.setReverb(mode != 'Neutral');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected
                                  ? MonotonTheme.copperGlow
                                  : MonotonTheme.card,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected
                                    ? MonotonTheme.copper
                                    : MonotonTheme.hairline,
                              ),
                            ),
                            child: Text(
                              mode,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: selected
                                    ? MonotonTheme.copperSoft
                                    : MonotonTheme.textSecondary,
                                fontSize: 11.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: RotaryKnob(
                        title: isId ? 'Speed / Slowed' : 'Slowed & Speed',
                        valueLabel: '${engine.speed.toStringAsFixed(2)}x',
                        value: speedNorm,
                        leftHint: '0.5x',
                        rightHint: '1.5x',
                        onChanged: (norm) {
                          final sp = (0.50 + norm * 1.00).clamp(0.50, 1.50);
                          engine.setSpeed(sp);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: RotaryKnob(
                        title: isId ? 'Volume Audio' : 'Volume Boost',
                        valueLabel: '${(engine.volume * 100).round()}%',
                        value: engine.volume.clamp(0.0, 1.0),
                        leftHint: '0%',
                        rightHint: '100%',
                        onChanged: engine.setVolume,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: _quickToggle(
                        label: 'Bass Boost',
                        value: engine.bassBoostEnabled,
                        onTap: () => engine.setBassBoost(!engine.bassBoostEnabled),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _quickToggle(
                        label: 'Tape Pitch',
                        value: engine.tapePitchEnabled,
                        onTap: () => engine.setTapePitch(!engine.tapePitchEnabled),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Text(
                  isId ? 'Timer Tidur' : 'Sleep Timer',
                  style: const TextStyle(
                    color: MonotonTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: MonotonTheme.obsidian.withAlpha(150),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: MonotonTheme.hairline),
                  ),
                  child: Row(
                    children: [0, 15, 30, 45, 60].map((mins) {
                      final selected = engine.sleepMinutesRemaining == mins;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => engine.setSleepTimer(mins),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected
                                  ? MonotonTheme.copper
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              mins == 0 ? (isId ? 'Mati' : 'Off') : '${mins}m',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: selected
                                    ? MonotonTheme.obsidian
                                    : MonotonTheme.textSecondary,
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quickToggle({
    required String label,
    required bool value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: value ? MonotonTheme.copperGlow : MonotonTheme.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: value ? MonotonTheme.copper : MonotonTheme.hairline,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              value ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 16,
              color: value ? MonotonTheme.copperSoft : MonotonTheme.textMuted,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: value ? MonotonTheme.cream : MonotonTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  final List<double> bands;

  _EqCurvePainter({required this.bands});

  @override
  void paint(Canvas canvas, Size size) {
    if (bands.isEmpty) return;
    final pts = <Offset>[];
    final step = size.width / bands.length;
    for (int i = 0; i < bands.length; i++) {
      final norm = ((bands[i].clamp(-12.0, 12.0) + 12.0) / 24.0);
      final x = step * i + step / 2;
      final y = size.height * (1.0 - norm);
      pts.add(Offset(x, y));
    }

    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = Colors.white.withAlpha(14)
        ..strokeWidth = 1,
    );

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = MonotonTheme.copper.withAlpha(55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = MonotonTheme.copperSoft,
    );
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) {
    return true;
  }
}
