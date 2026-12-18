import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../services/lyrics_service.dart';
import '../theme/monoton_theme.dart';

class LiveLyricPreview extends StatefulWidget {
  final AudioEngine engine;
  final VoidCallback onTap;

  const LiveLyricPreview({
    super.key,
    required this.engine,
    required this.onTap,
  });

  @override
  State<LiveLyricPreview> createState() => _LiveLyricPreviewState();
}

class _LiveLyricPreviewState extends State<LiveLyricPreview> {
  String? _trackKey;
  LyricsResult? _lyrics;
  int _offsetMs = 0;

  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(covariant LiveLyricPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    final Track? track = widget.engine.currentTrack;
    if (track == null) {
      if (_trackKey != null) {
        _trackKey = null;
        _lyrics = null;
      }
      return;
    }
    final key = '${track.id}__${track.title}';
    if (_trackKey == key) return;
    _trackKey = key;

    Future.wait([
      LyricsService.fetchLyrics(
        title: track.title,
        artist: track.artist,
        duration: widget.engine.duration > Duration.zero
            ? widget.engine.duration
            : track.duration,
      ),
      LyricsService.getSyncOffsetMs(track.title, track.artist),
    ]).then((res) {
      if (!mounted || _trackKey != key) return;
      setState(() {
        _lyrics = res[0] as LyricsResult?;
        _offsetMs = res[1] as int;
      });
    });
  }

  String _currentLine() {
    final res = _lyrics;
    final isId = widget.engine.language == 'id';
    if (res == null || res.isEmpty) {
      return isId
          ? 'Ketuk untuk membuka Lirik & Visualizer'
          : 'Tap to open Lyrics & Visualizer';
    }
    if (!res.isSynced) {
      return res.lines.first.text;
    }
    final pos = widget.engine.position +
        Duration(milliseconds: 200 + _offsetMs);
    int idx = -1;
    for (int i = 0; i < res.lines.length; i++) {
      if (pos >= res.lines[i].time) {
        idx = i;
      } else {
        break;
      }
    }
    if (idx < 0) {
      return isId ? '♪ Intro musik...' : '♪ Intro...';
    }
    return res.lines[idx].text;
  }

  @override
  Widget build(BuildContext context) {
    final text = _currentLine();
    final hasSynced = _lyrics?.isSynced == true;

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: hasSynced ? MonotonTheme.copperGlow.withAlpha(36) : MonotonTheme.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasSynced
                ? MonotonTheme.copper.withAlpha(90)
                : MonotonTheme.hairline,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.lyrics_rounded,
              size: 17,
              color: MonotonTheme.copperSoft,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: Text(
                  text,
                  key: ValueKey(text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hasSynced
                        ? MonotonTheme.cream
                        : MonotonTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: hasSynced ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.open_in_full_rounded,
              size: 14,
              color: MonotonTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
