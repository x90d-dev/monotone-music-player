import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../theme/monoton_theme.dart';
import '../widgets/artwork_view.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/live_lyric_preview.dart';
import '../widgets/playlist_sheets.dart';
import '../widgets/radial_spectrum_ring.dart';
import '../widgets/spectrum_bars_visualizer.dart';
import 'lyrics_screen.dart';

class NowPlayingScreen extends StatelessWidget {
  final VoidCallback? onCollapse;

  const NowPlayingScreen({super.key, this.onCollapse});

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openLyrics(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 340),
        pageBuilder: (_, __, ___) => const LyricsScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(curved),
            child: FadeTransition(opacity: curved, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioEngine>(
      builder: (context, engine, _) {
        final track = engine.currentTrack;
        final isId = engine.language == 'id';
        final plName = engine.activePlaylist?.name;
        final isSlowed = engine.speedPreset == SpeedPreset.slowed;
        final screenW = MediaQuery.sizeOf(context).width.clamp(320.0, 520.0);
        final ringSize = (screenW - 56).clamp(240.0, 310.0);
        final totalMs = engine.duration.inMilliseconds.clamp(1, 1 << 30);
        final progress = (engine.position.inMilliseconds / totalMs).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            if (track != null)
              Positioned.fill(
                child: Opacity(
                  opacity: 0.24,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 54, sigmaY: 54),
                    child: Transform.scale(
                      scale: 1.35,
                      child: ArtworkView(track: track, size: 420, borderRadius: 0),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      MonotonTheme.obsidian.withAlpha(track != null ? 165 : 255),
                      MonotonTheme.obsidian.withAlpha(232),
                      MonotonTheme.obsidian,
                    ],
                    stops: const [0.0, 0.56, 1.0],
                  ),
                ),
              ),
            ),

            SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 42),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: onCollapse,
                          tooltip: isId ? 'Kembali' : 'Back',
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: MonotonTheme.cream,
                            size: 28,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                plName ?? (isId ? 'Now Playing' : 'Now Playing'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: MonotonTheme.cream,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (engine.sleepMinutesRemaining > 0)
                                Text(
                                  'Sleep · ${engine.sleepMinutesRemaining}m',
                                  style: const TextStyle(
                                    color: MonotonTheme.copperSoft,
                                    fontSize: 11,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isId ? 'Lirik' : 'Lyrics',
                          onPressed: () => _openLyrics(context),
                          icon: const Icon(
                            Icons.lyrics_outlined,
                            color: MonotonTheme.copperSoft,
                            size: 22,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Equalizer',
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              backgroundColor: Colors.transparent,
                              isScrollControlled: true,
                              builder: (_) => const EqualizerSheet(),
                            );
                          },
                          icon: const Icon(
                            Icons.tune_rounded,
                            color: MonotonTheme.cream,
                            size: 22,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    RadialSpectrumRing(
                      playing: engine.isPlaying,
                      size: ringSize,
                      seed: track?.title.hashCode ?? 17,
                      child: ArtworkView(
                        track: track,
                        size: ringSize * 0.70,
                        borderRadius: 0,
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      track?.title ??
                          (isId ? 'Belum Ada Lagu' : 'No Track Selected'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MonotonTheme.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track?.artist ?? 'Monotone',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MonotonTheme.textSecondary,
                        fontSize: 14,
                      ),
                    ),

                    if (track != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isId ? 'Favorit' : 'Favorite',
                            onPressed: () => engine.toggleFavorite(track.id),
                            icon: Icon(
                              track.isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: track.isFavorite
                                  ? MonotonTheme.copper
                                  : MonotonTheme.textSecondary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: MonotonTheme.card,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: MonotonTheme.hairline),
                            ),
                            child: Text(
                              track.qualityBadge,
                              style: const TextStyle(
                                color: MonotonTheme.copperSoft,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isId ? 'Tambah ke Playlist' : 'Add to Playlist',
                            onPressed: () =>
                                showAddToPlaylistSheet(context, engine, track),
                            icon: const Icon(
                              Icons.playlist_add_rounded,
                              color: MonotonTheme.textSecondary,
                              size: 23,
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 12),

                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3.2,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                      ),
                      child: Slider(
                        value: progress,
                        onChanged: (v) {
                          final targetMs =
                              (engine.duration.inMilliseconds * v).round();
                          engine.seek(Duration(milliseconds: targetMs));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _fmt(engine.position),
                            style: const TextStyle(
                              color: MonotonTheme.textSecondary,
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            _fmt(engine.duration),
                            style: const TextStyle(
                              color: MonotonTheme.textSecondary,
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    SpectrumBarsVisualizer(
                      active: engine.isPlaying,
                      height: 46,
                      barCount: 44,
                      seed: (track?.title.hashCode ?? 42) + 7,
                    ),

                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: isId ? 'Acak / Urut' : 'Shuffle / Order',
                          onPressed: engine.toggleShuffle,
                          icon: Icon(
                            engine.shuffleEnabled
                                ? Icons.shuffle_rounded
                                : Icons.format_list_numbered_rounded,
                            color: engine.shuffleEnabled
                                ? MonotonTheme.copperSoft
                                : MonotonTheme.textMuted,
                            size: 23,
                          ),
                        ),
                        IconButton(
                          onPressed: engine.previousTrack,
                          icon: const Icon(
                            Icons.skip_previous_rounded,
                            color: MonotonTheme.cream,
                            size: 36,
                          ),
                        ),
                        GestureDetector(
                          onTap: engine.togglePlayPause,
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  MonotonTheme.copperSoft,
                                  MonotonTheme.copper,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: MonotonTheme.copper.withAlpha(110),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Icon(
                              engine.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: MonotonTheme.obsidian,
                              size: 36,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => engine.nextTrack(),
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            color: MonotonTheme.cream,
                            size: 36,
                          ),
                        ),
                        IconButton(
                          tooltip: isId ? 'Ulangi' : 'Repeat',
                          onPressed: engine.cycleMonotonRepeatMode,
                          icon: Icon(
                            engine.repeatMode == MonotonRepeatMode.one
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            color: engine.repeatMode != MonotonRepeatMode.off
                                ? MonotonTheme.copperSoft
                                : MonotonTheme.textMuted,
                            size: 23,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    Row(
                      children: [
                        Expanded(
                          child: _fxPill(
                            label: engine.reverbEnabled ? 'Reverb ON' : 'Reverb',
                            active: engine.reverbEnabled,
                            onTap: () => engine.setReverb(!engine.reverbEnabled),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _fxPill(
                            label: 'Slowed 0.88x',
                            active: isSlowed,
                            onTap: () {
                              if (isSlowed) {
                                engine.setSpeed(1.0, preset: SpeedPreset.normal);
                                engine.setReverb(false);
                              } else {
                                engine.activateSlowedReverb(speed: 0.88);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _fxPill(
                            label: '${engine.speed.toStringAsFixed(2)}x',
                            active: engine.speedPreset == SpeedPreset.spedUp,
                            onTap: () {
                              showModalBottomSheet(
                                context: context,
                                backgroundColor: Colors.transparent,
                                isScrollControlled: true,
                                builder: (_) => const EqualizerSheet(),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    LiveLyricPreview(
                      engine: engine,
                      onTap: () => _openLyrics(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fxPill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: active ? MonotonTheme.copperGlow : MonotonTheme.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? MonotonTheme.copper
                : MonotonTheme.hairline,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: active ? MonotonTheme.copperSoft : MonotonTheme.textSecondary,
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
