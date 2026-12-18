import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../services/voice_agent_service.dart';
import '../theme/monoton_theme.dart';
import 'main_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _waveController;
  late final AnimationController _introController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  double _targetProgress = 0.12;
  String _loadingLabel = 'Loading Audio Engine...';

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _fadeAnim = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.16),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: Curves.easeOutCubic,
      ),
    );

    _bootSequence();
  }

  Future<void> _bootSequence() async {
    await Future.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() {
      _targetProgress = 0.42;
      _loadingLabel = 'Memindai pustaka musik...';
    });

    final engine = context.read<AudioEngine>();
    final agent = context.read<VoiceAgentService>();

    await Future.wait([
      engine.scanDeviceMusic(),
      agent.refreshBackendAndLibrary(engine),
    ]).timeout(
      const Duration(seconds: 6),
      onTimeout: () => [],
    );

    if (!mounted) return;
    setState(() {
      _targetProgress = 0.85;
      _loadingLabel = 'Menyiapkan ruang audio & lirik...';
    });

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() {
      _targetProgress = 1.0;
      _loadingLabel = 'Siap diputar';
    });

    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 580),
        pageBuilder: (_, __, ___) => const MainShell(),
        transitionsBuilder: (_, anim, __, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _waveController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MonotonTheme.obsidian,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.18),
            radius: 0.88,
            colors: [
              Color(0x28F0A840),
              Color(0x0D161B26),
              MonotonTheme.obsidian,
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),

              FadeTransition(
                opacity: _fadeAnim,
                child: AnimatedBuilder(
                  animation: _waveController,
                  builder: (context, _) {
                    return CustomPaint(
                      size: const Size(148, 86),
                      painter: _GoldWaveMPainter(
                        phase: _waveController.value * 2 * pi,
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 18),

              FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: const Column(
                    children: [
                      Text(
                        'MONOTONE',
                        style: TextStyle(
                          color: MonotonTheme.copperSoft,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 6.2,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'LOCAL & AUDIO ENGINE',
                        style: TextStyle(
                          color: MonotonTheme.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 3.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 52),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 52),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: _targetProgress),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, _) {
                      final pct = (val * 100).round();
                      return Column(
                        children: [
                          SizedBox(
                            height: 4,
                            width: double.infinity,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(22),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                FractionallySizedBox(
                                  widthFactor: val.clamp(0.02, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      gradient: const LinearGradient(
                                        colors: [
                                          MonotonTheme.copper,
                                          MonotonTheme.copperSoft,
                                          MonotonTheme.cream,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: MonotonTheme.copper.withAlpha(140),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _loadingLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MonotonTheme.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$pct%',
                                style: const TextStyle(
                                  color: MonotonTheme.copperSoft,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              const Spacer(flex: 3),

              FadeTransition(
                opacity: _fadeAnim,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _featureBadge(Icons.graphic_eq_rounded, 'Reverb'),
                      _featureBadge(Icons.nightlight_round, 'Slowed'),
                      _featureBadge(Icons.speed_rounded, 'Speed'),
                      _featureBadge(Icons.download_rounded, 'Offline'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _featureBadge(IconData icon, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: MonotonTheme.card.withAlpha(200),
            border: Border.all(color: MonotonTheme.copper.withAlpha(70)),
          ),
          child: Icon(icon, size: 20, color: MonotonTheme.copperSoft),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: const TextStyle(
            color: MonotonTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _GoldWaveMPainter extends CustomPainter {
  final double phase;

  _GoldWaveMPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final midY = size.height * 0.52;
    const points = 80;

    for (int i = 0; i <= points; i++) {
      final t = i / points;
      final x = t * size.width;
      final env = pow(sin(t * pi), 0.72).toDouble();
      final breath = 1.0 + 0.08 * sin(phase);
      final wave = sin((t * 3.5 - 0.25) * 2 * pi + sin(phase) * 0.14);
      final y = midY - wave * (size.height * 0.42) * env * breath;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = MonotonTheme.copper.withAlpha(55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawPath(path, glowPaint);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          MonotonTheme.cream,
          MonotonTheme.copperSoft,
          MonotonTheme.copper,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _GoldWaveMPainter oldDelegate) {
    return oldDelegate.phase != phase;
  }
}
