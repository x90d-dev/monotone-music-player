import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track.dart';
import 'local_saver.dart';

class DownloadProgressEvent {
  final String status;
  final int progress;
  final String message;
  final Track? track;

  const DownloadProgressEvent({
    required this.status,
    required this.progress,
    required this.message,
    this.track,
  });
}

class SearchCandidate {
  final String id;
  final String title;
  final String artist;
  final Duration duration;
  final String source;
  final String? videoId;
  final String? streamUrl;
  final String? thumbnailUrl;
  final bool isOfficial;
  final int matchScore;

  const SearchCandidate({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.source,
    this.videoId,
    this.streamUrl,
    this.thumbnailUrl,
    this.isOfficial = false,
    this.matchScore = 0,
  });
}

class MusicDownloadService {
  static const String baseUrl = 'http://127.0.0.1:8765';

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
    'Accept': 'application/json, text/plain, */*',
  };

  static const List<String> _invidiousHosts = [
    'https://inv.nadeko.net',
    'https://invidious.nerdvpn.de',
    'https://yewtu.be',
    'https://invidious.privacyredirect.com',
  ];

  static const List<String> _pipedHosts = [
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.tokhmi.xyz',
    'https://pipedapi.moomoo.me',
    'https://api.piped.private.coffee',
    'https://pipedapi.adminforge.de',
  ];

  static const List<String> _unwantedKeywords = [
    'cover',
    'karaoke',
    'instrumental',
    'tutorial',
    'reaction',
    'parody',
    'piano',
    'guitar cover',
    'acoustic cover',
    'mashup',
    '8d',
    'bass boosted',
    'fancam',
    'ringtone',
    'teaser',
    'trailer',
    'snippet',
    'loop',
    '1 hour',
    '10 hours',
    'tiktok',
    'sped up',
    'nightcore',
    'slowed',
    'reverb',
    'chipmunk',
    'remix',
    'live at',
    'live performance',
    'concert',
    'fan made',
    'ai cover',
    'shorts',
  ];

  Future<bool> isBackendOnline() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/api/health'))
          .timeout(const Duration(seconds: 2));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<Track>> fetchDownloadedTracks() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/api/tracks'))
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final list = (data['tracks'] as List?) ?? [];
      return list
          .map((item) => _mapBackendTrack(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> _fetchItunesMeta(String query) async {
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': query,
        'media': 'music',
        'entity': 'song',
        'limit': '5',
      });
      final resp =
          await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = (data['results'] as List?) ?? [];
        if (results.isEmpty) return null;

        final qLower = query.toLowerCase();
        Map<String, dynamic>? best;
        int bestScore = -999;
        final tokens = qLower
            .split(RegExp(r'\s+'))
            .where((t) => t.length >= 2)
            .toList();

        for (final raw in results) {
          final item = raw as Map<String, dynamic>;
          final tName = ((item['trackName'] as String?) ?? '').toLowerCase();
          final aName = ((item['artistName'] as String?) ?? '').toLowerCase();
          int score = 0;
          if (tName == qLower) score += 40;
          if (aName == qLower) score += 20;
          final combined = '$aName $tName';
          for (final tok in tokens) {
            if (combined.contains(tok)) score += 10;
          }
          if (tName.contains('karaoke') || tName.contains('cover')) score -= 40;
          if (tName.contains('instrumental') && !qLower.contains('instrumental')) {
            score -= 35;
          }
          if (score > bestScore) {
            bestScore = score;
            best = item;
          }
        }
        return best;
      }
    } catch (_) {}
    return null;
  }

  int _scoreCandidate({
    required String title,
    required String artist,
    required Duration duration,
    required String userQuery,
    Map<String, dynamic>? itunes,
  }) {
    final tLower = title.toLowerCase();
    final aLower = artist.toLowerCase();
    final qLower = userQuery.toLowerCase();
    int score = 0;

    final isTopic = aLower.endsWith(' - topic') || aLower.endsWith(' topic');
    final isVevo = aLower.contains('vevo');
    final isOfficialAudio = tLower.contains('official audio') ||
        tLower.contains('provided to youtube') ||
        tLower.contains('(audio)');
    final isOfficialVideo = tLower.contains('official music video') ||
        tLower.contains('official video') ||
        tLower.contains('official mv') ||
        tLower.contains('official lyric');

    if (isTopic) score += 52;
    if (isOfficialAudio) score += 36;
    if (isVevo) score += 32;
    if (isOfficialVideo) score += 18;
    if (tLower.contains('audio') && !tLower.contains('8d')) score += 8;

    final qTokens = qLower
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length >= 2)
        .toList();
    final combined = '$aLower $tLower';
    int matched = 0;
    for (final tok in qTokens) {
      if (combined.contains(tok)) {
        score += 10;
        matched++;
      }
    }
    if (qTokens.isNotEmpty && matched == 0) {
      score -= 45;
    }

    if (itunes != null) {
      final iTrack = ((itunes['trackName'] as String?) ?? '').toLowerCase();
      final iArtist = ((itunes['artistName'] as String?) ?? '').toLowerCase();
      final iMillis = (itunes['trackTimeMillis'] as int?) ?? 0;

      if (iTrack.isNotEmpty && tLower.contains(iTrack)) score += 20;
      if (iArtist.isNotEmpty && (aLower.contains(iArtist) || tLower.contains(iArtist))) {
        score += 22;
      }

      if (iMillis > 20000 && duration.inSeconds > 0) {
        final diffSec = (duration.inSeconds - (iMillis / 1000).round()).abs();
        if (diffSec <= 6) {
          score += 26;
        } else if (diffSec <= 15) {
          score += 14;
        } else if (diffSec <= 35) {
          score += 4;
        } else if (diffSec > 60) {
          score -= 22;
        }
      }
    }

    final sec = duration.inSeconds;
    if (sec > 0 && sec < 55) {
      score -= 55;
    } else if (sec > 720) {
      score -= 45;
    } else if (sec >= 120 && sec <= 420) {
      score += 6;
    }

    for (final bad in _unwantedKeywords) {
      if (tLower.contains(bad) && !qLower.contains(bad)) {
        score -= 55;
      }
    }
    if (aLower.contains('karaoke') && !qLower.contains('karaoke')) score -= 60;
    if (aLower.contains('cover') && !qLower.contains('cover')) score -= 45;
    if (aLower.contains('slowed') && !qLower.contains('slowed')) score -= 50;

    return score;
  }

  bool _looksOfficial({
    required String title,
    required String artist,
    required int score,
  }) {
    final tLower = title.toLowerCase();
    final aLower = artist.toLowerCase();
    return aLower.endsWith(' - topic') ||
        aLower.contains('vevo') ||
        tLower.contains('official audio') ||
        tLower.contains('official music video') ||
        tLower.contains('official video') ||
        score >= 58;
  }

  String _cleanOfficialTitle(String rawTitle, Map<String, dynamic>? itunes, int score) {
    if (itunes != null && score >= 45) {
      final t = (itunes['trackName'] as String?) ?? '';
      if (t.isNotEmpty) return t;
    }
    return rawTitle
        .replaceAll(
          RegExp(
            r'\s*[\(\[]\s*(official|music video|lyric|lyrics|audio|visualizer|hd|4k|hq|mv)[^)\]]*[\)\]]',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }

  String _cleanOfficialArtist(String rawArtist, Map<String, dynamic>? itunes, int score) {
    if (itunes != null && score >= 45) {
      final a = (itunes['artistName'] as String?) ?? '';
      if (a.isNotEmpty) return a;
    }
    return rawArtist
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
  }

  Future<List<SearchCandidate>> searchSongs(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final itunes = await _fetchItunesMeta(q);
    final enrichedQuery = (itunes != null)
        ? '${itunes['artistName']} ${itunes['trackName']} official audio'
        : '$q official audio';

    final List<SearchCandidate> results = [];
    final Set<String> seenIds = {};

    if (!kIsWeb) {
      final yt = YoutubeExplode();
      try {
        var searchList = await yt.search
            .search(enrichedQuery)
            .timeout(const Duration(seconds: 10));
        if (searchList.isEmpty) {
          searchList =
              await yt.search.search(q).timeout(const Duration(seconds: 9));
        }
        for (final v in searchList.where((e) => !e.isLive).take(12)) {
          final id = 'yt_${v.id.value}';
          if (!seenIds.add(id)) continue;
          final dur = v.duration ?? const Duration(minutes: 3, seconds: 30);
          final score = _scoreCandidate(
            title: v.title,
            artist: v.author,
            duration: dur,
            userQuery: q,
            itunes: itunes,
          );
          if (score < -25) continue;
          results.add(
            SearchCandidate(
              id: id,
              title: v.title,
              artist: v.author
                  .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), ''),
              duration: dur,
              source: 'youtube',
              videoId: v.id.value,
              thumbnailUrl: v.thumbnails.highResUrl,
              isOfficial: _looksOfficial(
                title: v.title,
                artist: v.author,
                score: score,
              ),
              matchScore: score,
            ),
          );
        }
      } catch (e) {
        debugPrint('[SearchSongs] YoutubeExplode error: $e');
      } finally {
        yt.close();
      }
    }

    if (results.isEmpty) {
      for (final host in _invidiousHosts) {
        try {
          final uri = Uri.parse(
            '$host/api/v1/search?q=${Uri.encodeQueryComponent(enrichedQuery)}&type=video',
          );
          final resp =
              await http.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
          if (resp.statusCode != 200) continue;
          final list = jsonDecode(resp.body) as List<dynamic>;
          for (final raw in list.take(10)) {
            final item = raw as Map<String, dynamic>;
            final vid = item['videoId'] as String?;
            if (vid == null || vid.isEmpty) continue;
            final id = 'inv_$vid';
            if (!seenIds.add(id)) continue;
            final durSec = (item['lengthSeconds'] as int?) ?? 210;
            if (durSec > 0 && durSec < 50) continue;
            final rawTitle = (item['title'] as String?) ?? q;
            final rawAuthor = (item['author'] as String?) ?? 'Unknown Artist';
            final dur = Duration(seconds: durSec > 0 ? durSec : 210);
            final score = _scoreCandidate(
              title: rawTitle,
              artist: rawAuthor,
              duration: dur,
              userQuery: q,
              itunes: itunes,
            );
            final thumbs = (item['videoThumbnails'] as List?) ?? [];
            String? thumbUrl;
            if (thumbs.isNotEmpty) {
              thumbUrl = (thumbs.first as Map<String, dynamic>)['url'] as String?;
            }
            results.add(
              SearchCandidate(
                id: id,
                title: rawTitle,
                artist: rawAuthor
                    .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), ''),
                duration: dur,
                source: 'invidious',
                videoId: vid,
                thumbnailUrl: thumbUrl,
                isOfficial: _looksOfficial(
                  title: rawTitle,
                  artist: rawAuthor,
                  score: score,
                ),
                matchScore: score,
              ),
            );
          }
          if (results.isNotEmpty) break;
        } catch (_) {}
      }
    }

    if (results.length < 3) {
      try {
        final audiusUri = Uri.parse(
          'https://api.audius.co/v1/tracks/search?query=${Uri.encodeQueryComponent(q)}&app_name=Monoton',
        );
        final resp = await http
            .get(audiusUri, headers: _headers)
            .timeout(const Duration(seconds: 7));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
          final data = (decoded['data'] as List?) ?? [];
          for (final raw in data.take(3)) {
            final item = raw as Map<String, dynamic>;
            final tid = item['id']?.toString();
            if (tid == null || tid.isEmpty) continue;
            final user = item['user'] as Map<String, dynamic>?;
            final artwork = item['artwork'] as Map<String, dynamic>?;
            final durSec = (item['duration'] as int?) ?? 200;
            final rawTitle = (item['title'] as String?) ?? q;
            final rawArtist = (user?['name'] as String?) ?? 'Audius Artist';
            final score = _scoreCandidate(
              title: rawTitle,
              artist: rawArtist,
              duration: Duration(seconds: durSec),
              userQuery: q,
              itunes: itunes,
            ) - 18;
            if (score < 5) continue;
            results.add(
              SearchCandidate(
                id: 'audius_$tid',
                title: rawTitle,
                artist: rawArtist,
                duration: Duration(seconds: durSec),
                source: 'audius',
                streamUrl:
                    'https://api.audius.co/v1/tracks/$tid/stream?app_name=Monoton',
                thumbnailUrl: artwork?['480x480'] as String? ??
                    artwork?['150x150'] as String?,
                isOfficial: false,
                matchScore: score,
              ),
            );
          }
        }
      } catch (_) {}
    }

    results.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return results.take(10).toList();
  }

  Stream<DownloadProgressEvent> downloadCandidate(
    SearchCandidate candidate,
  ) async* {
    if (candidate.source == 'audius' && candidate.streamUrl != null) {
      yield DownloadProgressEvent(
        status: 'downloading',
        progress: 35,
        message: 'Mengunduh audio penuh: ${candidate.title}',
      );
      if (!kIsWeb) {
        final localPath = await LocalDownloadSaver.saveRemoteAudioToDevice(
          candidate.streamUrl!,
          candidate.title,
        );
        if (localPath != null) {
          final artBytes =
              await LocalDownloadSaver.downloadImageBytes(candidate.thumbnailUrl);
          final track = Track(
            id: candidate.id,
            title: candidate.title,
            artist: candidate.artist,
            album: 'Monotone Downloads',
            duration: candidate.duration,
            qualityBadge: 'MP3 320K',
            sourceType: TrackSourceType.localFile,
            pathOrUrl: localPath,
            artworkBytes: artBytes,
            artworkUrl: candidate.thumbnailUrl,
            isDownloaded: true,
          );
          yield DownloadProgressEvent(
            status: 'completed',
            progress: 100,
            message: 'Unduhan selesai: ${track.title}',
            track: track,
          );
          return;
        }
      } else {
        final track = Track(
          id: candidate.id,
          title: candidate.title,
          artist: candidate.artist,
          album: 'Monotone Cloud',
          duration: candidate.duration,
          qualityBadge: 'MP3 STREAM',
          sourceType: TrackSourceType.networkStream,
          pathOrUrl: candidate.streamUrl,
          artworkUrl: candidate.thumbnailUrl,
          isDownloaded: true,
        );
        yield DownloadProgressEvent(
          status: 'completed',
          progress: 100,
          message: 'Siap diputar: ${track.title}',
          track: track,
        );
        return;
      }
    }

    if (candidate.videoId != null) {
      yield DownloadProgressEvent(
        status: 'downloading',
        progress: 30,
        message: 'Mengunduh: ${candidate.title}...',
      );
      final itunes =
          await _fetchItunesMeta('${candidate.artist} ${candidate.title}');
      final ytTrack = await _downloadByVideoId(
        candidate.videoId!,
        fallbackTitle: candidate.title,
        fallbackArtist: candidate.artist,
        fallbackDuration: candidate.duration,
        fallbackThumb: candidate.thumbnailUrl,
        itunes: itunes,
        matchScore: candidate.matchScore,
      );
      if (ytTrack != null) {
        yield DownloadProgressEvent(
          status: 'completed',
          progress: 100,
          message: 'Unduhan selesai: ${ytTrack.title}',
          track: ytTrack,
        );
        return;
      }
    }

    await for (final evt
        in downloadSong('${candidate.artist} ${candidate.title}')) {
      yield evt;
    }
  }

  Future<Track?> _downloadByVideoId(
    String videoId, {
    required String fallbackTitle,
    required String fallbackArtist,
    Duration? fallbackDuration,
    String? fallbackThumb,
    Map<String, dynamic>? itunes,
    int matchScore = 50,
  }) async {
    if (!kIsWeb) {
      final yt = YoutubeExplode();
      try {
        final manifest = await yt.videos.streamsClient
            .getManifest(videoId)
            .timeout(const Duration(seconds: 15));
        final audioStreams = manifest.audioOnly.toList();
        if (audioStreams.isNotEmpty) {
          audioStreams.sort((a, b) {
            final aMp4 = a.container.name.toLowerCase() == 'mp4' ? 1 : 0;
            final bMp4 = b.container.name.toLowerCase() == 'mp4' ? 1 : 0;
            if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
            return b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond);
          });
          final streamInfo = audioStreams.first;
          final ext =
              streamInfo.container.name.toLowerCase() == 'mp4' ? '.m4a' : '.webm';
          final audioStream = yt.videos.streamsClient.get(streamInfo);

          final title = _cleanOfficialTitle(fallbackTitle, itunes, matchScore);
          final artist = _cleanOfficialArtist(fallbackArtist, itunes, matchScore);
          final album = (itunes != null && matchScore >= 45)
              ? ((itunes['collectionName'] as String?) ?? 'Monotone Downloads')
              : 'Monotone Downloads';
          final artUrl = (itunes != null && matchScore >= 45)
              ? ((itunes['artworkUrl100'] as String?) ?? '')
                  .replaceAll('100x100bb', '600x600bb')
              : '';

          final localPath = await LocalDownloadSaver.saveAudioStreamToDevice(
            audioStream,
            streamInfo.size.totalBytes,
            title,
            ext: ext,
          );
          if (localPath != null) {
            final artBytes = await LocalDownloadSaver.downloadImageBytes(
              artUrl.isNotEmpty ? artUrl : fallbackThumb,
            );
            return Track(
              id: 'yt_$videoId',
              title: title,
              artist: artist,
              album: album,
              duration:
                  fallbackDuration ?? const Duration(minutes: 3, seconds: 30),
              qualityBadge:
                  '${(streamInfo.bitrate.kiloBitsPerSecond).round()}K ${ext.replaceFirst('.', '').toUpperCase()}',
              sourceType: TrackSourceType.localFile,
              pathOrUrl: localPath,
              artworkBytes: artBytes,
              artworkUrl: artUrl.isNotEmpty ? artUrl : fallbackThumb,
              isDownloaded: true,
            );
          }
        }
      } catch (e) {
        debugPrint('[YoutubeExplode] Direct videoId failed ($videoId): $e');
      } finally {
        yt.close();
      }
    }

    final invTrack = await _tryInvidiousStreamById(
      videoId,
      fallbackTitle: fallbackTitle,
      fallbackArtist: fallbackArtist,
      fallbackThumb: fallbackThumb,
      itunes: itunes,
      matchScore: matchScore,
    );
    if (invTrack != null) return invTrack;

    return _tryPipedStreamById(
      videoId,
      fallbackTitle: fallbackTitle,
      fallbackArtist: fallbackArtist,
      fallbackThumb: fallbackThumb,
      itunes: itunes,
      matchScore: matchScore,
    );
  }

  Future<Track?> _tryInvidiousStreamById(
    String videoId, {
    required String fallbackTitle,
    required String fallbackArtist,
    String? fallbackThumb,
    Map<String, dynamic>? itunes,
    int matchScore = 50,
  }) async {
    for (final host in _invidiousHosts) {
      try {
        final resp = await http
            .get(Uri.parse('$host/api/v1/videos/$videoId'), headers: _headers)
            .timeout(const Duration(seconds: 9));
        if (resp.statusCode != 200) continue;

        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final adaptive = (json['adaptiveFormats'] as List?) ?? [];
        final audioFormats = adaptive
            .map((e) => e as Map<String, dynamic>)
            .where((f) => ((f['type'] as String?) ?? '').startsWith('audio/'))
            .toList();
        if (audioFormats.isEmpty) continue;

        audioFormats.sort((a, b) {
          final aM4a = ((a['type'] as String?) ?? '').contains('mp4') ? 1 : 0;
          final bM4a = ((b['type'] as String?) ?? '').contains('mp4') ? 1 : 0;
          if (aM4a != bM4a) return bM4a.compareTo(aM4a);
          final aBit = int.tryParse(a['bitrate']?.toString() ?? '0') ?? 0;
          final bBit = int.tryParse(b['bitrate']?.toString() ?? '0') ?? 0;
          return bBit.compareTo(aBit);
        });

        final chosen = audioFormats.first;
        final streamUrl = chosen['url'] as String?;
        if (streamUrl == null || streamUrl.isEmpty) continue;

        final rawTitle = (json['title'] as String?) ?? fallbackTitle;
        final rawArtist = (json['author'] as String?) ?? fallbackArtist;
        final title = _cleanOfficialTitle(rawTitle, itunes, matchScore);
        final artist = _cleanOfficialArtist(rawArtist, itunes, matchScore);
        final album = (itunes != null && matchScore >= 45)
            ? ((itunes['collectionName'] as String?) ?? 'Monotone Downloads')
            : 'Monotone Downloads';
        final artUrl = (itunes != null && matchScore >= 45)
            ? ((itunes['artworkUrl100'] as String?) ?? '')
                .replaceAll('100x100bb', '600x600bb')
            : '';

        final localPath =
            await LocalDownloadSaver.saveRemoteAudioToDevice(streamUrl, title);
        if (localPath == null) continue;

        final artBytes = await LocalDownloadSaver.downloadImageBytes(
          artUrl.isNotEmpty ? artUrl : fallbackThumb,
        );
        final bitrate =
            int.tryParse(chosen['bitrate']?.toString() ?? '128000') ?? 128000;

        return Track(
          id: 'inv_$videoId',
          title: title,
          artist: artist,
          album: album,
          duration: Duration(seconds: (json['lengthSeconds'] as int?) ?? 210),
          qualityBadge: '${(bitrate / 1000).round()}K M4A',
          sourceType: TrackSourceType.localFile,
          pathOrUrl: localPath,
          artworkBytes: artBytes,
          artworkUrl: artUrl.isNotEmpty ? artUrl : fallbackThumb,
          isDownloaded: true,
        );
      } catch (e) {
        debugPrint('[Invidious] Error ($host/$videoId): $e');
      }
    }
    return null;
  }

  Future<Track?> _tryPipedStreamById(
    String videoId, {
    required String fallbackTitle,
    required String fallbackArtist,
    String? fallbackThumb,
    Map<String, dynamic>? itunes,
    int matchScore = 50,
  }) async {
    for (final host in _pipedHosts) {
      try {
        final streamResp = await http
            .get(Uri.parse('$host/streams/$videoId'), headers: _headers)
            .timeout(const Duration(seconds: 9));
        if (streamResp.statusCode != 200) continue;

        final streamJson = jsonDecode(streamResp.body) as Map<String, dynamic>;
        final audioStreams = (streamJson['audioStreams'] as List?) ?? [];
        if (audioStreams.isEmpty) continue;

        final sorted = audioStreams
            .map((e) => e as Map<String, dynamic>)
            .toList()
          ..sort((a, b) {
            final aM4a =
                ((a['mimeType'] as String?) ?? '').contains('mp4') ? 1 : 0;
            final bM4a =
                ((b['mimeType'] as String?) ?? '').contains('mp4') ? 1 : 0;
            if (aM4a != bM4a) return bM4a.compareTo(aM4a);
            final aBit = (a['bitrate'] as int?) ?? 0;
            final bBit = (b['bitrate'] as int?) ?? 0;
            return bBit.compareTo(aBit);
          });

        final chosen = sorted.first;
        final streamUrl = chosen['url'] as String?;
        if (streamUrl == null || streamUrl.isEmpty) continue;

        final rawTitle = (streamJson['title'] as String?) ?? fallbackTitle;
        final rawArtist = (streamJson['uploader'] as String?) ?? fallbackArtist;
        final title = _cleanOfficialTitle(rawTitle, itunes, matchScore);
        final artist = _cleanOfficialArtist(rawArtist, itunes, matchScore);
        final album = (itunes != null && matchScore >= 45)
            ? ((itunes['collectionName'] as String?) ?? 'Monotone Downloads')
            : 'Monotone Downloads';
        final artUrl = (itunes != null && matchScore >= 45)
            ? ((itunes['artworkUrl100'] as String?) ?? '')
                .replaceAll('100x100bb', '600x600bb')
            : '';
        final thumb =
            (streamJson['thumbnailUrl'] as String?) ?? fallbackThumb ?? '';

        final localPath =
            await LocalDownloadSaver.saveRemoteAudioToDevice(streamUrl, title);
        if (localPath == null) continue;

        final artBytes = await LocalDownloadSaver.downloadImageBytes(
          artUrl.isNotEmpty ? artUrl : thumb,
        );
        final bitrateK =
            (((chosen['bitrate'] as int?) ?? 128000) / 1000).round();

        return Track(
          id: 'piped_$videoId',
          title: title,
          artist: artist,
          album: album,
          duration:
              Duration(seconds: (streamJson['duration'] as int?) ?? 210),
          qualityBadge: '${bitrateK}K M4A',
          sourceType: TrackSourceType.localFile,
          pathOrUrl: localPath,
          artworkBytes: artBytes,
          artworkUrl:
              artUrl.isNotEmpty ? artUrl : (thumb.isNotEmpty ? thumb : null),
          isDownloaded: true,
        );
      } catch (e) {
        debugPrint('[Piped] Stream error ($host/$videoId): $e');
      }
    }
    return null;
  }

  Future<Track?> _tryInvidiousSearchAndDownload(
    String query,
    String enrichedQuery,
    Map<String, dynamic>? itunes,
  ) async {
    for (final host in _invidiousHosts) {
      try {
        final uri = Uri.parse(
          '$host/api/v1/search?q=${Uri.encodeQueryComponent(enrichedQuery)}&type=video',
        );
        final resp =
            await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
        if (resp.statusCode != 200) continue;

        final items = (jsonDecode(resp.body) as List<dynamic>)
            .map((e) => e as Map<String, dynamic>)
            .toList();

        items.sort((a, b) {
          final sA = _scoreCandidate(
            title: (a['title'] as String?) ?? '',
            artist: (a['author'] as String?) ?? '',
            duration: Duration(seconds: (a['lengthSeconds'] as int?) ?? 0),
            userQuery: query,
            itunes: itunes,
          );
          final sB = _scoreCandidate(
            title: (b['title'] as String?) ?? '',
            artist: (b['author'] as String?) ?? '',
            duration: Duration(seconds: (b['lengthSeconds'] as int?) ?? 0),
            userQuery: query,
            itunes: itunes,
          );
          return sB.compareTo(sA);
        });

        for (final item in items.take(3)) {
          final vid = item['videoId'] as String?;
          final durSec = (item['lengthSeconds'] as int?) ?? 0;
          if (vid == null || vid.isEmpty) continue;
          if (durSec > 0 && durSec < 50) continue;

          final rawTitle = (item['title'] as String?) ?? query;
          final rawArtist = (item['author'] as String?) ?? 'Unknown Artist';
          final score = _scoreCandidate(
            title: rawTitle,
            artist: rawArtist,
            duration: Duration(seconds: durSec),
            userQuery: query,
            itunes: itunes,
          );
          if (score < 0) continue;

          final thumbs = (item['videoThumbnails'] as List?) ?? [];
          final thumbUrl = thumbs.isNotEmpty
              ? (thumbs.first as Map<String, dynamic>)['url'] as String?
              : null;

          final track = await _tryInvidiousStreamById(
            vid,
            fallbackTitle: rawTitle,
            fallbackArtist: rawArtist,
            fallbackThumb: thumbUrl,
            itunes: itunes,
            matchScore: score,
          );
          if (track != null) return track;
        }
      } catch (e) {
        debugPrint('[InvidiousSearch] Error ($host): $e');
      }
    }
    return null;
  }

  Future<Track?> _tryPipedFullDownload(
    String query,
    String enrichedQuery,
    Map<String, dynamic>? itunes,
  ) async {
    for (final host in _pipedHosts) {
      try {
        final searchUri = Uri.parse(
          '$host/search?q=${Uri.encodeQueryComponent(enrichedQuery)}&filter=music_songs',
        );
        final searchResp = await http
            .get(searchUri, headers: _headers)
            .timeout(const Duration(seconds: 8));
        if (searchResp.statusCode != 200) continue;

        final searchJson = jsonDecode(searchResp.body) as Map<String, dynamic>;
        final items = ((searchJson['items'] as List?) ?? [])
            .map((e) => e as Map<String, dynamic>)
            .toList();
        if (items.isEmpty) continue;

        items.sort((a, b) {
          final sA = _scoreCandidate(
            title: (a['title'] as String?) ?? '',
            artist: (a['uploaderName'] as String?) ?? '',
            duration: Duration(seconds: (a['duration'] as int?) ?? 0),
            userQuery: query,
            itunes: itunes,
          );
          final sB = _scoreCandidate(
            title: (b['title'] as String?) ?? '',
            artist: (b['uploaderName'] as String?) ?? '',
            duration: Duration(seconds: (b['duration'] as int?) ?? 0),
            userQuery: query,
            itunes: itunes,
          );
          return sB.compareTo(sA);
        });

        for (final item in items.take(3)) {
          final urlPath = (item['url'] as String?) ?? '';
          final durationSec = (item['duration'] as int?) ?? 0;
          if (durationSec > 0 && durationSec < 50) continue;

          final rawTitle = (item['title'] as String?) ?? query;
          final rawArtist = (item['uploaderName'] as String?) ?? 'Unknown Artist';
          final score = _scoreCandidate(
            title: rawTitle,
            artist: rawArtist,
            duration: Duration(seconds: durationSec),
            userQuery: query,
            itunes: itunes,
          );
          if (score < 0) continue;

          String? videoId;
          final match = RegExp(r'v=([A-Za-z0-9_-]{6,})').firstMatch(urlPath);
          if (match != null) {
            videoId = match.group(1);
          } else if (urlPath.isNotEmpty && !urlPath.contains('/')) {
            videoId = urlPath;
          }
          if (videoId == null || videoId.isEmpty) continue;

          final track = await _tryPipedStreamById(
            videoId,
            fallbackTitle: rawTitle,
            fallbackArtist: rawArtist,
            fallbackThumb: item['thumbnail'] as String?,
            itunes: itunes,
            matchScore: score,
          );
          if (track != null) return track;
        }
      } catch (e) {
        debugPrint('[PipedFallback] Error ($host): $e');
      }
    }
    return null;
  }

  Future<Track?> _tryAudiusDownload(
    String query,
    Map<String, dynamic>? itunes,
  ) async {
    try {
      final uri = Uri.parse(
        'https://api.audius.co/v1/tracks/search?query=${Uri.encodeQueryComponent(query)}&app_name=Monoton',
      );
      final resp =
          await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;

      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final data = (decoded['data'] as List?) ?? [];
      if (data.isEmpty) return null;

      Map<String, dynamic>? best;
      int bestScore = -999;
      for (final raw in data.take(5)) {
        final item = raw as Map<String, dynamic>;
        final user = item['user'] as Map<String, dynamic>?;
        final s = _scoreCandidate(
          title: (item['title'] as String?) ?? '',
          artist: (user?['name'] as String?) ?? '',
          duration: Duration(seconds: (item['duration'] as int?) ?? 0),
          userQuery: query,
          itunes: itunes,
        );
        if (s > bestScore) {
          bestScore = s;
          best = item;
        }
      }

      if (best == null || bestScore < 20) return null;

      final tid = best['id']?.toString();
      if (tid == null || tid.isEmpty) return null;

      final title = (best['title'] as String?) ?? query;
      final user = best['user'] as Map<String, dynamic>?;
      final artist = (user?['name'] as String?) ?? 'Audius Artist';
      final artwork = best['artwork'] as Map<String, dynamic>?;
      final artUrl =
          artwork?['480x480'] as String? ?? artwork?['150x150'] as String?;
      final durSec = (best['duration'] as int?) ?? 200;
      final streamUrl =
          'https://api.audius.co/v1/tracks/$tid/stream?app_name=Monoton';

      final localPath =
          await LocalDownloadSaver.saveRemoteAudioToDevice(streamUrl, title);
      if (localPath == null) return null;

      final artBytes = await LocalDownloadSaver.downloadImageBytes(artUrl);
      return Track(
        id: 'audius_$tid',
        title: title,
        artist: artist,
        album: 'Monotone Downloads',
        duration: Duration(seconds: durSec),
        qualityBadge: 'MP3 320K',
        sourceType: TrackSourceType.localFile,
        pathOrUrl: localPath,
        artworkBytes: artBytes,
        artworkUrl: artUrl,
        isDownloaded: true,
      );
    } catch (e) {
      debugPrint('[Audius] Error: $e');
      return null;
    }
  }

  Stream<DownloadProgressEvent> downloadSong(String query) async* {
    final backendUp = await isBackendOnline();

    if (backendUp) {
      yield DownloadProgressEvent(
        status: 'searching',
        progress: 10,
        message: 'Mencari versi official "$query"...',
      );
      try {
        final startResp = await http
            .post(
              Uri.parse('$baseUrl/api/download'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'query': '$query official audio'}),
            )
            .timeout(const Duration(seconds: 6));

        if (startResp.statusCode == 202) {
          final startData = jsonDecode(startResp.body) as Map<String, dynamic>;
          final jobId = startData['job_id'] as String;

          while (true) {
            await Future.delayed(const Duration(milliseconds: 650));
            final pollResp = await http
                .get(Uri.parse('$baseUrl/api/job?id=$jobId'))
                .timeout(const Duration(seconds: 4));
            if (pollResp.statusCode != 200) break;

            final job = jsonDecode(pollResp.body) as Map<String, dynamic>;
            final status = (job['status'] as String?) ?? 'downloading';
            final progress = (job['progress'] as int?) ?? 30;
            final message = (job['message'] as String?) ?? 'Memproses...';

            if (status == 'completed' && job['track'] != null) {
              var track = _mapBackendTrack(job['track'] as Map<String, dynamic>);
              if (!kIsWeb && track.pathOrUrl != null) {
                final localPath = await LocalDownloadSaver.saveRemoteAudioToDevice(
                  track.pathOrUrl!,
                  track.title,
                );
                if (localPath != null) {
                  track = track.copyWith(
                    sourceType: TrackSourceType.localFile,
                    pathOrUrl: localPath,
                  );
                }
              }
              yield DownloadProgressEvent(
                status: 'completed',
                progress: 100,
                message: 'Unduhan selesai: ${track.title}',
                track: track,
              );
              return;
            }
            if (status == 'not_found' || status == 'error') {
              break;
            }
            yield DownloadProgressEvent(
              status: status,
              progress: progress,
              message: message,
            );
          }
        }
      } catch (e) {
        debugPrint('[MusicDownloadService] Backend error: $e');
      }
    }

    final itunes = await _fetchItunesMeta(query);
    final enrichedQuery = (itunes != null)
        ? '${itunes['artistName']} ${itunes['trackName']} official audio'
        : '$query official audio';

    if (!kIsWeb) {
      yield DownloadProgressEvent(
        status: 'searching',
        progress: 18,
        message: 'Mencari versi studio "$query"...',
      );

      final yt = YoutubeExplode();
      try {
        var searchResults = await yt.search
            .search(enrichedQuery)
            .timeout(const Duration(seconds: 12));
        if (searchResults.isEmpty) {
          searchResults =
              await yt.search.search(query).timeout(const Duration(seconds: 10));
        }

        final scored = searchResults
            .where((v) => !v.isLive)
            .map((v) {
              final dur = v.duration ?? const Duration(minutes: 3, seconds: 30);
              final s = _scoreCandidate(
                title: v.title,
                artist: v.author,
                duration: dur,
                userQuery: query,
                itunes: itunes,
              );
              return MapEntry(v, s);
            })
            .where((e) => e.value >= -10)
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        for (final entry in scored.take(3)) {
          final video = entry.key;
          yield DownloadProgressEvent(
            status: 'downloading',
            progress: 42,
            message: 'Mengunduh: ${video.title}',
          );
          final track = await _downloadByVideoId(
            video.id.value,
            fallbackTitle: video.title,
            fallbackArtist: video.author,
            fallbackDuration: video.duration,
            fallbackThumb: video.thumbnails.highResUrl,
            itunes: itunes,
            matchScore: entry.value,
          );
          if (track != null) {
            yield DownloadProgressEvent(
              status: 'completed',
              progress: 100,
              message: 'Unduhan selesai: ${track.title}',
              track: track,
            );
            return;
          }
        }
      } catch (e) {
        debugPrint('[YoutubeExplode] Search error: $e');
      } finally {
        yt.close();
      }

      yield const DownloadProgressEvent(
        status: 'downloading',
        progress: 62,
        message: 'Mencari di server audio cadangan...',
      );
      final invTrack =
          await _tryInvidiousSearchAndDownload(query, enrichedQuery, itunes);
      if (invTrack != null) {
        yield DownloadProgressEvent(
          status: 'completed',
          progress: 100,
          message: 'Unduhan selesai: ${invTrack.title}',
          track: invTrack,
        );
        return;
      }

      final pipedTrack =
          await _tryPipedFullDownload(query, enrichedQuery, itunes);
      if (pipedTrack != null) {
        yield DownloadProgressEvent(
          status: 'completed',
          progress: 100,
          message: 'Unduhan selesai: ${pipedTrack.title}',
          track: pipedTrack,
        );
        return;
      }

      final audiusTrack = await _tryAudiusDownload(query, itunes);
      if (audiusTrack != null) {
        yield DownloadProgressEvent(
          status: 'completed',
          progress: 100,
          message: 'Unduhan selesai: ${audiusTrack.title}',
          track: audiusTrack,
        );
        return;
      }
    }

    yield DownloadProgressEvent(
      status: 'searching',
      progress: 40,
      message: 'Mencari "$query" untuk streaming...',
    );

    if (kIsWeb) {
      final candidates = await searchSongs(query);
      if (candidates.isNotEmpty) {
        final top = candidates.first;
        if (top.streamUrl != null) {
          final track = Track(
            id: top.id,
            title: top.title,
            artist: top.artist,
            album: 'Monotone Cloud',
            duration: top.duration,
            qualityBadge: 'MP3 STREAM',
            sourceType: TrackSourceType.networkStream,
            pathOrUrl: top.streamUrl,
            artworkUrl: top.thumbnailUrl,
            isDownloaded: true,
          );
          yield DownloadProgressEvent(
            status: 'completed',
            progress: 100,
            message: 'Siap diputar: ${track.title}',
            track: track,
          );
          return;
        }
      }
    }

    yield DownloadProgressEvent(
      status: 'not_found',
      progress: 0,
      message: 'Versi official "$query" tidak ditemukan. Coba ketik "Artis - Judul".',
    );
  }

  Track _mapBackendTrack(Map<String, dynamic> item) {
    final streamRel = item['stream_url'] as String?;
    final coverRel = item['cover_url'] as String?;
    final fullStream = (streamRel != null && streamRel.isNotEmpty)
        ? (streamRel.startsWith('http') ? streamRel : '$baseUrl$streamRel')
        : null;
    final fullCover = (coverRel != null && coverRel.isNotEmpty)
        ? (coverRel.startsWith('http') ? coverRel : '$baseUrl$coverRel')
        : null;

    return Track(
      id: (item['id'] as String?) ??
          'dl_${DateTime.now().millisecondsSinceEpoch}',
      title: (item['title'] as String?) ?? 'Unknown Title',
      artist: (item['artist'] as String?) ?? 'Unknown Artist',
      album: (item['album'] as String?) ?? 'Monotone Downloads',
      duration: Duration(seconds: (item['duration_sec'] as int?) ?? 210),
      qualityBadge: (item['quality_badge'] as String?) ?? 'MP3 320K',
      sourceType: TrackSourceType.networkStream,
      pathOrUrl: fullStream,
      artworkUrl: fullCover,
      isDownloaded: true,
    );
  }
}
