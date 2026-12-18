import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../services/lyrics_service.dart';
import '../theme/monoton_theme.dart';
import '../widgets/spectrum_bars_visualizer.dart';

class LyricsScreen extends StatefulWidget {
  final VoidCallback? onClose;

  const LyricsScreen({super.key, this.onClose});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _lineKeys = [];

  String? _loadedTrackKey;
  LyricsResult? _lyrics;
  bool _loading = false;
  int _lastActiveIndex = -1;
  int _syncOffsetMs = 0;

  Timer? _clockTimer;
  Duration _lastEnginePos = Duration.zero;
  DateTime _lastEngineTick = DateTime.now();
  Duration _smoothPos = Duration.zero;

  bool _userScrolling = false;
  Timer? _resumeAutoScrollTimer;

  static const Duration _lookaheadLead = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 65), (_) {
      if (!mounted) return;
      final engine = context.read<AudioEngine>();
      if (engine.isPlaying) {
        final elapsedMs = DateTime.now().difference(_lastEngineTick).inMilliseconds;
        final interpolated = _lastEnginePos +
            Duration(milliseconds: (elapsedMs * engine.speed).round());
        final clamped = interpolated > engine.duration && engine.duration > Duration.zero
            ? engine.duration
            : interpolated;
        if ((clamped - _smoothPos).inMilliseconds.abs() >= 40) {
          setState(() => _smoothPos = clamped);
        }
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _resumeAutoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncClockWithEngine(AudioEngine engine) {
    final enginePos = engine.position;
    if ((enginePos - _lastEnginePos).inMilliseconds.abs() > 0 || !engine.isPlaying) {
      _lastEnginePos = enginePos;
      _lastEngineTick = DateTime.now();
      _smoothPos = enginePos;
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtOffset(int ms) {
    if (ms == 0) return '0.0s';
    final sec = (ms / 1000.0).toStringAsFixed(1);
    return ms > 0 ? '+${sec}s' : '${sec}s';
  }

  void _ensureLyricsLoaded(AudioEngine engine, {bool forceRefresh = false}) {
    final track = engine.currentTrack;
    if (track == null) {
      if (_loadedTrackKey != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _loadedTrackKey = null;
              _lyrics = null;
              _lineKeys = [];
              _loading = false;
              _syncOffsetMs = 0;
            });
          }
        });
      }
      return;
    }

    final key = '${track.id}__${track.title}';
    if (!forceRefresh && _loadedTrackKey == key) return;
    _loadedTrackKey = key;
    _lastActiveIndex = -1;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        _loading = true;
        if (forceRefresh) {
          _lyrics = null;
          _lineKeys = [];
        }
      });

      final results = await Future.wait([
        LyricsService.fetchLyrics(
          title: track.title,
          artist: track.artist,
          duration:
              engine.duration > Duration.zero ? engine.duration : track.duration,
          forceRefresh: forceRefresh,
        ),
        LyricsService.getSyncOffsetMs(track.title, track.artist),
      ]);

      if (!mounted || _loadedTrackKey != key) return;
      final res = results[0] as LyricsResult?;
      final offset = results[1] as int;

      setState(() {
        _lyrics = res;
        _syncOffsetMs = offset;
        _lineKeys = List.generate(res?.lines.length ?? 0, (_) => GlobalKey());
        _loading = false;
      });
    });
  }

  Duration get _effectivePos =>
      _smoothPos + _lookaheadLead + Duration(milliseconds: _syncOffsetMs);

  int _findActiveLineIndex(LyricsResult? res, Duration pos) {
    if (res == null || !res.isSynced || res.lines.isEmpty) return -1;
    int active = -1;
    for (int i = 0; i < res.lines.length; i++) {
      if (pos >= res.lines[i].time) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  double _lineProgress(LyricsResult res, int idx, Duration pos, Duration totalDur) {
    if (!res.isSynced || idx < 0 || idx >= res.lines.length) return 1.0;
    final start = res.lines[idx].time;
    final end = (idx + 1 < res.lines.length)
        ? res.lines[idx + 1].time
        : (totalDur > start ? totalDur : start + const Duration(seconds: 4));
    final spanMs = (end - start).inMilliseconds.clamp(350, 30000);
    final elapsedMs = (pos - start).inMilliseconds;
    return (elapsedMs / spanMs).clamp(0.0, 1.0);
  }

  void _scrollToActiveLine(int index, {bool force = false}) {
    if (index < 0 || index >= _lineKeys.length) return;
    if (!force && (_userScrolling || index == _lastActiveIndex)) return;
    _lastActiveIndex = index;

    final ctx = _lineKeys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.40,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _adjustOffset(AudioEngine engine, int deltaMs) async {
    final track = engine.currentTrack;
    if (track == null) return;
    final next = deltaMs == 0 ? 0 : (_syncOffsetMs + deltaMs).clamp(-15000, 15000);
    setState(() {
      _syncOffsetMs = next;
      _lastActiveIndex = -1;
    });
    await LyricsService.saveSyncOffsetMs(track.title, track.artist, next);
  }

  void _showManualSearchDialog(AudioEngine engine) {
    final track = engine.currentTrack;
    if (track == null) return;
    final isId = engine.language == 'id';
    final ctrl = TextEditingController(
      text:
          '${LyricsService.cleanArtist(track.artist)} ${LyricsService.cleanQueryTitle(track.title)}'
              .trim(),
    );
    List<LyricsResult> results = [];
    bool searching = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: MonotonTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> runSearch() async {
              setModalState(() => searching = true);
              final found = await LyricsService.searchLyrics(ctrl.text);
              setModalState(() {
                results = found;
                searching = false;
              });
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SizedBox(
                height: 410,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(40),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isId ? 'Cari Lirik yang Cocok' : 'Pick Matching Lyrics',
                      style: const TextStyle(
                        color: MonotonTheme.cream,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            style: const TextStyle(color: MonotonTheme.textPrimary),
                            onSubmitted: (_) => runSearch(),
                            decoration: InputDecoration(
                              hintText: isId
                                  ? 'Artis & Judul Lagu'
                                  : 'Artist & Song Title',
                              hintStyle:
                                  const TextStyle(color: MonotonTheme.textMuted),
                              filled: true,
                              fillColor: MonotonTheme.card,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: runSearch,
                          style: IconButton.styleFrom(
                            backgroundColor: MonotonTheme.copper,
                            foregroundColor: MonotonTheme.obsidian,
                            fixedSize: const Size(44, 44),
                          ),
                          icon: const Icon(Icons.search_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (searching)
                      const Expanded(
                        child: Center(
                          child: CircularProgressIndicator(
                            color: MonotonTheme.copper,
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: results.isEmpty
                            ? Center(
                                child: Text(
                                  isId
                                      ? 'Tekan cari untuk melihat daftar lirik LRCLIB.'
                                      : 'Tap search to browse LRCLIB matches.',
                                  style: const TextStyle(
                                    color: MonotonTheme.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: results.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final item = results[i];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      item.trackName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: MonotonTheme.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${item.artistName} · ${item.isSynced ? "Synced LRC (${item.lines.length} baris)" : "Teks biasa"}',
                                      style: TextStyle(
                                        color: item.isSynced
                                            ? MonotonTheme.copperSoft
                                            : MonotonTheme.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: MonotonTheme.copperSoft,
                                    ),
                                    onTap: () async {
                                      await LyricsService.saveCustomMatch(
                                        track.title,
                                        track.artist,
                                        item,
                                      );
                                      if (!mounted) return;
                                      setState(() {
                                        _lyrics = item;
                                        _lineKeys = List.generate(
                                          item.lines.length,
                                          (_) => GlobalKey(),
                                        );
                                        _lastActiveIndex = -1;
                                      });
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                                  );
                                },
                              ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(ctrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioEngine>(
      builder: (context, engine, _) {
        _syncClockWithEngine(engine);
        _ensureLyricsLoaded(engine);

        final track = engine.currentTrack;
        final isId = engine.language == 'id';
        final effPos = _effectivePos;
        final activeIdx = _findActiveLineIndex(_lyrics, effPos);

        if (activeIdx >= 0 && !_userScrolling) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _scrollToActiveLine(activeIdx),
          );
        }

        final totalMs = engine.duration.inMilliseconds.clamp(1, 1 << 30);
        final progress = (_smoothPos.inMilliseconds / totalMs).clamp(0.0, 1.0);

        return Scaffold(
          backgroundColor: MonotonTheme.obsidian,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed:
                                widget.onClose ?? () => Navigator.pop(context),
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
                                  isId
                                      ? 'Visualizer & Lirik'
                                      : 'Audio Visualizer & Lyrics',
                                  style: const TextStyle(
                                    color: MonotonTheme.cream,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (track != null)
                                  Text(
                                    '${track.title} · ${track.artist}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: MonotonTheme.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: isId
                                ? 'Pilih Versi Lirik'
                                : 'Search Lyrics',
                            onPressed: track != null
                                ? () => _showManualSearchDialog(engine)
                                : null,
                            icon: const Icon(
                              Icons.search_rounded,
                              color: MonotonTheme.copperSoft,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                        decoration: BoxDecoration(
                          color: MonotonTheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: MonotonTheme.hairline),
                        ),
                        child: SpectrumBarsVisualizer(
                          active: engine.isPlaying,
                          height: 82,
                          barCount: 40,
                          seed: track?.title.hashCode ?? 21,
                        ),
                      ),
                    ),

                    if (_lyrics != null && _lyrics!.isSynced)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: MonotonTheme.copperGlow,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: MonotonTheme.copperSoft,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isId ? 'Karaoke Sync' : 'Live Sync',
                                    style: const TextStyle(
                                      color: MonotonTheme.copperSoft,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            _syncBtn('-0.5s', () => _adjustOffset(engine, -500)),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => _adjustOffset(engine, 0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: MonotonTheme.card,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _fmtOffset(_syncOffsetMs),
                                  style: TextStyle(
                                    color: _syncOffsetMs == 0
                                        ? MonotonTheme.textSecondary
                                        : MonotonTheme.copperSoft,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            _syncBtn('+0.5s', () => _adjustOffset(engine, 500)),
                          ],
                        ),
                      ),

                    Expanded(
                      child: Stack(
                        children: [
                          if (track == null)
                            Center(
                              child: Text(
                                isId
                                    ? 'Putar lagu untuk menampilkan lirik.'
                                    : 'Play a song to view lyrics.',
                                style: const TextStyle(
                                  color: MonotonTheme.textMuted,
                                ),
                              ),
                            )
                          else if (_loading)
                            const Center(
                              child: CircularProgressIndicator(
                                color: MonotonTheme.copper,
                              ),
                            )
                          else if (_lyrics == null || _lyrics!.isEmpty)
                            _buildEmptyLyrics(isId, engine)
                          else
                            NotificationListener<ScrollNotification>(
                              onNotification: (notif) {
                                if (notif is ScrollStartNotification &&
                                    notif.dragDetails != null) {
                                  _userScrolling = true;
                                  _resumeAutoScrollTimer?.cancel();
                                } else if (notif is ScrollEndNotification &&
                                    _userScrolling) {
                                  _resumeAutoScrollTimer?.cancel();
                                  _resumeAutoScrollTimer = Timer(
                                    const Duration(seconds: 3),
                                    () {
                                      if (!mounted) return;
                                      setState(() => _userScrolling = false);
                                      _scrollToActiveLine(activeIdx, force: true);
                                    },
                                  );
                                }
                                return false;
                              },
                              child: ShaderMask(
                                shaderCallback: (rect) {
                                  return const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.white,
                                      Colors.white,
                                      Colors.transparent,
                                    ],
                                    stops: [0.0, 0.12, 0.88, 1.0],
                                  ).createShader(rect);
                                },
                                blendMode: BlendMode.dstIn,
                                child: SingleChildScrollView(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    56,
                                    20,
                                    160,
                                  ),
                                  child: Column(
                                    children: [
                                      if (_lyrics!.isSynced && activeIdx == -1)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 18),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const Icon(
                                                Icons.music_note_rounded,
                                                size: 16,
                                                color: MonotonTheme.copperSoft,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isId ? 'Intro musik...' : 'Intro...',
                                                style: const TextStyle(
                                                  color: MonotonTheme.copperSoft,
                                                  fontSize: 13.5,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                      ...List.generate(
                                        _lyrics!.lines.length,
                                        (idx) {
                                          final line = _lyrics!.lines[idx];
                                          final isActive =
                                              _lyrics!.isSynced && idx == activeIdx;
                                          final isPast =
                                              _lyrics!.isSynced &&
                                              activeIdx >= 0 &&
                                              idx < activeIdx;
                                          final sweep = isActive
                                              ? _lineProgress(
                                                  _lyrics!,
                                                  idx,
                                                  effPos,
                                                  engine.duration,
                                                )
                                              : 0.0;

                                          return GestureDetector(
                                            key: idx < _lineKeys.length
                                                ? _lineKeys[idx]
                                                : null,
                                            onTap: _lyrics!.isSynced
                                                ? () {
                                                    final seekTarget = line.time -
                                                        Duration(
                                                          milliseconds:
                                                              _syncOffsetMs,
                                                        );
                                                    engine.seek(
                                                      seekTarget.isNegative
                                                          ? Duration.zero
                                                          : seekTarget,
                                                    );
                                                    setState(() {
                                                      _userScrolling = false;
                                                      _lastEnginePos =
                                                          seekTarget.isNegative
                                                              ? Duration.zero
                                                              : seekTarget;
                                                      _lastEngineTick =
                                                          DateTime.now();
                                                      _smoothPos = _lastEnginePos;
                                                    });
                                                  }
                                                : null,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 260,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              width: double.infinity,
                                              margin: const EdgeInsets.symmetric(
                                                vertical: 5,
                                              ),
                                              padding: EdgeInsets.symmetric(
                                                horizontal: isActive ? 16 : 12,
                                                vertical: isActive ? 12 : 8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isActive
                                                    ? MonotonTheme.copperGlow
                                                        .withAlpha(42)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: isActive
                                                    ? Border.all(
                                                        color: MonotonTheme.copper
                                                            .withAlpha(110),
                                                      )
                                                    : null,
                                              ),
                                              child: isActive
                                                  ? _KaraokeSweepText(
                                                      text: line.text,
                                                      progress: sweep,
                                                    )
                                                  : Text(
                                                      line.text,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        color: isPast
                                                            ? MonotonTheme.textMuted
                                                                .withAlpha(155)
                                                            : MonotonTheme
                                                                .textPrimary
                                                                .withAlpha(
                                                                _lyrics!.isSynced
                                                                    ? 140
                                                                    : 225,
                                                              ),
                                                        fontSize: 15.5,
                                                        fontWeight: FontWeight.w500,
                                                        height: 1.42,
                                                      ),
                                                    ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          if (_userScrolling && _lyrics?.isSynced == true)
                            Positioned(
                              bottom: 14,
                              right: 18,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _userScrolling = false);
                                  _scrollToActiveLine(activeIdx, force: true);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: MonotonTheme.copper,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withAlpha(120),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.my_location_rounded,
                                        size: 15,
                                        color: MonotonTheme.obsidian,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isId ? 'Ikuti Lirik' : 'Follow',
                                        style: const TextStyle(
                                          color: MonotonTheme.obsidian,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                      decoration: BoxDecoration(
                        color: MonotonTheme.surface,
                        border: Border(
                          top: BorderSide(color: MonotonTheme.hairline),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                _fmt(_smoothPos),
                                style: const TextStyle(
                                  color: MonotonTheme.textMuted,
                                  fontSize: 11,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 5,
                                    ),
                                  ),
                                  child: Slider(
                                    value: progress,
                                    onChanged: (v) {
                                      final targetMs =
                                          (engine.duration.inMilliseconds * v)
                                              .round();
                                      final target =
                                          Duration(milliseconds: targetMs);
                                      engine.seek(target);
                                      setState(() {
                                        _lastEnginePos = target;
                                        _lastEngineTick = DateTime.now();
                                        _smoothPos = target;
                                      });
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                _fmt(engine.duration),
                                style: const TextStyle(
                                  color: MonotonTheme.textMuted,
                                  fontSize: 11,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed: engine.previousTrack,
                                icon: const Icon(
                                  Icons.skip_previous_rounded,
                                  color: MonotonTheme.cream,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(width: 14),
                              GestureDetector(
                                onTap: engine.togglePlayPause,
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const BoxDecoration(
                                    color: MonotonTheme.copper,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    engine.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: MonotonTheme.obsidian,
                                    size: 30,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              IconButton(
                                onPressed: () => engine.nextTrack(),
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  color: MonotonTheme.cream,
                                  size: 30,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _syncBtn(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: MonotonTheme.cardLight,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MonotonTheme.hairline),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: MonotonTheme.cream,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyLyrics(bool isId, AudioEngine engine) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.lyrics_outlined,
              size: 46,
              color: MonotonTheme.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              isId
                  ? 'Lirik otomatis belum ditemukan'
                  : 'Lyrics not found automatically',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MonotonTheme.cream,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isId
                  ? 'Cari manual berdasarkan artis & judul lagu untuk lirik tersinkronisasi.'
                  : 'Search manually by artist & title to pick synced lyrics.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MonotonTheme.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => _showManualSearchDialog(engine),
              style: ElevatedButton.styleFrom(
                backgroundColor: MonotonTheme.copper,
                foregroundColor: MonotonTheme.obsidian,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: Text(
                isId ? 'Cari Lirik' : 'Search Lyrics',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KaraokeSweepText extends StatelessWidget {
  final String text;
  final double progress;

  const _KaraokeSweepText({
    required this.text,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    return ShaderMask(
      shaderCallback: (bounds) {
        final stop = p.clamp(0.02, 0.98);
        return LinearGradient(
          colors: const [
            MonotonTheme.copperSoft,
            MonotonTheme.cream,
            Color(0x88F6F4F0),
          ],
          stops: [
            (stop - 0.12).clamp(0.0, 1.0),
            stop,
            (stop + 0.08).clamp(0.0, 1.0),
          ],
        ).createShader(bounds);
      },
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          height: 1.38,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}
