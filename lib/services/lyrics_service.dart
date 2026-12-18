import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LyricLine {
  final Duration time;
  final String text;

  const LyricLine({required this.time, required this.text});
}

class LyricsResult {
  final String trackName;
  final String artistName;
  final bool isSynced;
  final List<LyricLine> lines;
  final String rawPlain;

  const LyricsResult({
    required this.trackName,
    required this.artistName,
    required this.isSynced,
    required this.lines,
    required this.rawPlain,
  });

  bool get isEmpty => lines.isEmpty && rawPlain.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'trackName': trackName,
        'artistName': artistName,
        'isSynced': isSynced,
        'rawPlain': rawPlain,
        'lines': lines
            .map((e) => {'ms': e.time.inMilliseconds, 't': e.text})
            .toList(),
      };

  factory LyricsResult.fromJson(Map<String, dynamic> json) {
    final rawLines = (json['lines'] as List?) ?? [];
    return LyricsResult(
      trackName: (json['trackName'] as String?) ?? '',
      artistName: (json['artistName'] as String?) ?? '',
      isSynced: (json['isSynced'] as bool?) ?? false,
      rawPlain: (json['rawPlain'] as String?) ?? '',
      lines: rawLines
          .map((e) => LyricLine(
                time: Duration(milliseconds: (e['ms'] as int?) ?? 0),
                text: (e['t'] as String?) ?? '',
              ))
          .toList(),
    );
  }
}

class LyricsService {
  static const String _cachePrefix = 'monotone_lyrics_v1_';
  static const Map<String, String> _headers = {
    'User-Agent': 'Monotone/1.0 (https://github.com/x90d)',
    'Accept': 'application/json',
  };

  static String _cacheKey(String title, String artist) {
    final clean = '${artist.toLowerCase().trim()}__${title.toLowerCase().trim()}'
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    return '$_cachePrefix$clean';
  }

  static String cleanQueryTitle(String title) {
    var t = title;
    t = t.replaceAll(
      RegExp(
        r'\s*[\(\[]\s*(official|music video|lyric|lyrics|audio|visualizer|hd|4k|hq|mv|slowed|reverb|sped up|nightcore|remaster|remastered|feat\.?|ft\.?)[^)\]]*[\)\]]',
        caseSensitive: false,
      ),
      '',
    );
    t = t.replaceAll(RegExp(r'\s+-\s+official.*$', caseSensitive: false), '');
    return t.trim();
  }

  static String cleanArtist(String artist) {
    var a = artist.replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '');
    a = a.replaceAll(RegExp(r'VEVO$', caseSensitive: false), '');
    if (a.toLowerCase() == 'unknown artist' || a.toLowerCase() == 'monoton') {
      return '';
    }
    return a.trim();
  }

  static List<LyricLine> parseLrc(String lrc) {
    final reg = RegExp(r'\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\](.*)');
    final result = <LyricLine>[];

    for (final rawLine in lrc.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = reg.firstMatch(line);
      if (match == null) continue;
      final mins = int.tryParse(match.group(1) ?? '0') ?? 0;
      final secs = int.tryParse(match.group(2) ?? '0') ?? 0;
      final fracStr = match.group(3) ?? '0';
      final ms = fracStr.length == 2
          ? (int.tryParse(fracStr) ?? 0) * 10
          : (fracStr.length == 1
              ? (int.tryParse(fracStr) ?? 0) * 100
              : (int.tryParse(fracStr) ?? 0));
      final text = (match.group(4) ?? '').trim();
      if (text.isEmpty) continue;
      result.add(
        LyricLine(
          time: Duration(minutes: mins, seconds: secs, milliseconds: ms),
          text: text,
        ),
      );
    }

    result.sort((a, b) => a.time.compareTo(b.time));
    return result;
  }

  static LyricsResult? _fromLrclibItem(Map<String, dynamic> item) {
    final synced = (item['syncedLyrics'] as String?) ?? '';
    final plain = (item['plainLyrics'] as String?) ?? '';
    final trackName = (item['trackName'] as String?) ?? '';
    final artistName = (item['artistName'] as String?) ?? '';

    if (synced.trim().isNotEmpty) {
      final parsed = parseLrc(synced);
      if (parsed.isNotEmpty) {
        return LyricsResult(
          trackName: trackName,
          artistName: artistName,
          isSynced: true,
          lines: parsed,
          rawPlain: plain,
        );
      }
    }

    if (plain.trim().isNotEmpty) {
      final lines = plain
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map((e) => LyricLine(time: Duration.zero, text: e))
          .toList();
      return LyricsResult(
        trackName: trackName,
        artistName: artistName,
        isSynced: false,
        lines: lines,
        rawPlain: plain,
      );
    }
    return null;
  }

  static Future<LyricsResult?> getCachedLyrics(String title, String artist) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(title, artist));
      if (raw == null || raw.isEmpty) return null;
      return LyricsResult.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveCache(String title, String artist, LyricsResult res) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey(title, artist), jsonEncode(res.toJson()));
    } catch (_) {}
  }

  static Future<LyricsResult?> fetchLyrics({
    required String title,
    required String artist,
    Duration? duration,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await getCachedLyrics(title, artist);
      if (cached != null && !cached.isEmpty) return cached;
    }

    final cleanT = cleanQueryTitle(title);
    final cleanA = cleanArtist(artist);
    if (cleanT.isEmpty) return null;

    if (cleanA.isNotEmpty) {
      try {
        final params = <String, String>{
          'track_name': cleanT,
          'artist_name': cleanA,
        };
        if (duration != null && duration.inSeconds > 20) {
          params['duration'] = duration.inSeconds.toString();
        }
        final uri = Uri.https('lrclib.net', '/api/get', params);
        final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
        if (resp.statusCode == 200) {
          final item = jsonDecode(resp.body) as Map<String, dynamic>;
          final parsed = _fromLrclibItem(item);
          if (parsed != null) {
            await _saveCache(title, artist, parsed);
            return parsed;
          }
        }
      } catch (e) {
        debugPrint('[Lyrics] Exact get error: $e');
      }
    }

    final searchQuery = cleanA.isNotEmpty ? '$cleanA $cleanT' : cleanT;
    final candidates = await searchLyrics(searchQuery);
    if (candidates.isNotEmpty) {
      candidates.sort((a, b) {
        if (a.isSynced != b.isSynced) return a.isSynced ? -1 : 1;
        return b.lines.length.compareTo(a.lines.length);
      });
      final best = candidates.first;
      await _saveCache(title, artist, best);
      return best;
    }

    return null;
  }

  static Future<List<LyricsResult>> searchLyrics(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    try {
      final uri = Uri.https('lrclib.net', '/api/search', {'q': q});
      final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];
      final rawList = jsonDecode(resp.body) as List<dynamic>;
      final results = <LyricsResult>[];
      for (final raw in rawList.take(8)) {
        final parsed = _fromLrclibItem(raw as Map<String, dynamic>);
        if (parsed != null) results.add(parsed);
      }
      return results;
    } catch (e) {
      debugPrint('[Lyrics] Search error: $e');
      return [];
    }
  }

  static Future<void> saveCustomMatch(
    String trackTitle,
    String trackArtist,
    LyricsResult chosen,
  ) async {
    await _saveCache(trackTitle, trackArtist, chosen);
  }

  static const String _offsetPrefix = 'monotone_lyric_offset_v1_';

  static String _offsetKey(String title, String artist) {
    final clean = '${artist.toLowerCase().trim()}__${title.toLowerCase().trim()}'
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    return '$_offsetPrefix$clean';
  }

  static Future<int> getSyncOffsetMs(String title, String artist) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_offsetKey(title, artist)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> saveSyncOffsetMs(String title, String artist, int offsetMs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_offsetKey(title, artist), offsetMs);
    } catch (_) {}
  }
}
