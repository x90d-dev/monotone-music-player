import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../theme/monoton_theme.dart';
import 'artwork_view.dart';
import 'playing_bars.dart';

class MiniPlayer extends StatelessWidget {
  final VoidCallback onTap;

  const MiniPlayer({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioEngine>(
      builder: (context, engine, _) {
        final track = engine.currentTrack;
        if (track == null) return const SizedBox.shrink();

        final totalMs = engine.duration.inMilliseconds.clamp(1, 1 << 30);
        final progress = (engine.position.inMilliseconds / totalMs).clamp(0.0, 1.0);

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xE018181D),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withAlpha(20)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x88000000),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
                        child: Row(
                          children: [
                            ArtworkView(track: track, size: 42, borderRadius: 10),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: MonotonTheme.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      if (engine.isPlaying) ...[
                                        const PlayingBars(
                                          active: true,
                                          barCount: 3,
                                          height: 9,
                                          barWidth: 2,
                                          spacing: 1.6,
                                          color: MonotonTheme.copper,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Flexible(
                                        child: Text(
                                          track.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: MonotonTheme.textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                      if ((engine.speed - 1.0).abs() > 0.01) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '${engine.speed.toStringAsFixed(2)}x',
                                          style: const TextStyle(
                                            color: MonotonTheme.copperSoft,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: engine.togglePlayPause,
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                backgroundColor: MonotonTheme.cream,
                                foregroundColor: MonotonTheme.obsidian,
                                fixedSize: const Size(36, 36),
                              ),
                              icon: Icon(
                                engine.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              onPressed: () => engine.nextTrack(),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                color: MonotonTheme.cream,
                                size: 23,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 2,
                        width: double.infinity,
                        child: Stack(
                          children: [
                            Container(color: Colors.white.withAlpha(14)),
                            FractionallySizedBox(
                              widthFactor: progress,
                              child: Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      MonotonTheme.copper,
                                      MonotonTheme.copperSoft,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
