import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'device_scanner.dart';
import 'metadata_extractor.dart';
import 'web_fx_bridge.dart';

enum MonotonRepeatMode { off, all, one }

enum SpeedPreset { normal, slowed, spedUp, custom }

class AudioEngine extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  static const MethodChannel _androidFx = MethodChannel('monoton/audiofx');
  bool get _useAndroidNativeFx => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final Random _random = Random();

  final List<Track> _tracks = [];
  final List<Playlist> _playlists = [];
  final List<String> _queueIds = [];
  final List<String> _shuffleHistoryIds = [];
  final List<String> _playedInCycleIds = [];

  String? _activePlaylistId;
  int _currentIndex = -1;
  bool _hasPreparedCurrentTrack = false;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 0.9;
  int _lastSavedPosSec = -1;

  double _speed = 1.0;
  SpeedPreset _speedPreset = SpeedPreset.normal;
  bool _reverbEnabled = false;
  bool _bassBoostEnabled = false;
  bool _tapePitchEnabled = true;
  final List<double> _eqBands = [0.0, 0.0, 0.0, 0.0, 0.0];

  bool _shuffleEnabled = false;
  MonotonRepeatMode _repeatMode = MonotonRepeatMode.all;

  Timer? _sleepTimer;
  int _sleepMinutesRemaining = 0;

  String _language = 'id';
  String _audioQuality = 'Lossless / 320K MP3';
  String _storagePath = 'Internal / Monoton';
  String? _savedScanFolder;
  bool _isScanning = false;
  bool get isScanning => _isScanning;

  AudioEngine() {
    _initPlayer();
    _loadPreferences();
  }

  List<Track> get tracks => List.unmodifiable(_tracks);
  List<Playlist> get playlists => List.unmodifiable(_playlists);
  String? get activePlaylistId => _activePlaylistId;
  Playlist? get activePlaylist {
    if (_activePlaylistId == null) return null;
    try {
      return _playlists.firstWhere((p) => p.id == _activePlaylistId);
    } catch (_) {
      return null;
    }
  }

  List<Track> get activeQueueTracks {
    if (_queueIds.isEmpty) return List.unmodifiable(_tracks);
    final Map<String, Track> byId = {for (final t in _tracks) t.id: t};
    final resolved = <Track>[];
    for (final id in _queueIds) {
      final t = byId[id];
      if (t != null) resolved.add(t);
    }
    return resolved.isEmpty ? List.unmodifiable(_tracks) : List.unmodifiable(resolved);
  }

  int get currentIndex => _currentIndex;
  Track? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _tracks.length) ? _tracks[_currentIndex] : null;

  int get currentQueueIndex {
    final cur = currentTrack;
    if (cur == null) return -1;
    return activeQueueTracks.indexWhere((t) => t.id == cur.id);
  }

  bool get isPlaying => _isPlaying;
  Duration get position => _position;
  Duration get duration => _duration.inMilliseconds > 0
      ? _duration
      : (currentTrack?.duration ?? const Duration(minutes: 3, seconds: 30));
  double get volume => _volume;
  double get speed => _speed;
  SpeedPreset get speedPreset => _speedPreset;
  bool get reverbEnabled => _reverbEnabled;
  bool get bassBoostEnabled => _bassBoostEnabled;
  bool get tapePitchEnabled => _tapePitchEnabled;
  List<double> get eqBands => List.unmodifiable(_eqBands);
  bool get shuffleEnabled => _shuffleEnabled;
  MonotonRepeatMode get repeatMode => _repeatMode;
  int get sleepMinutesRemaining => _sleepMinutesRemaining;
  String get language => _language;
  String get audioQuality => _audioQuality;
  String get storagePath => _storagePath;

  void _initPlayer() {
    if (_useAndroidNativeFx) {
      _androidFx.setMethodCallHandler((call) async {
        if (call.method == 'onPosition') {
          final args = Map<dynamic, dynamic>.from(call.arguments as Map);
          _position = Duration(milliseconds: (args['positionMs'] as int?) ?? 0);
          final durMs = (args['durationMs'] as int?) ?? 0;
          if (durMs > 0) _duration = Duration(milliseconds: durMs);
          _maybeSavePositionPeriodically();
          notifyListeners();
        } else if (call.method == 'onState') {
          _isPlaying = (call.arguments as bool?) ?? false;
          if (!_isPlaying) {
            savePlaybackState();
          }
          notifyListeners();
        } else if (call.method == 'onComplete') {
          _handleTrackCompleted();
        } else if (call.method == 'onMediaAction') {
          final action = call.arguments as String?;
          if (action == 'next') {
            nextTrack();
          } else if (action == 'prev') {
            previousTrack();
          }
        }
      });
    }
    _player.onPositionChanged.listen((pos) {
      _position = pos;
      _maybeSavePositionPeriodically();
      notifyListeners();
    });

    _player.onDurationChanged.listen((dur) {
      _duration = dur;
      notifyListeners();
    });

    _player.onPlayerStateChanged.listen((state) {
      _isPlaying = state == PlayerState.playing;
      if (!_isPlaying) {
        savePlaybackState();
      }
      notifyListeners();
    });

    _player.onPlayerComplete.listen((_) {
      _handleTrackCompleted();
    });
  }

  void _maybeSavePositionPeriodically() {
    final sec = _position.inSeconds;
    if (sec > 0 && (sec - _lastSavedPosSec).abs() >= 3) {
      _lastSavedPosSec = sec;
      savePlaybackState();
    }
  }

  Future<void> savePlaybackState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cur = currentTrack;
      if (cur != null) {
        await prefs.setString('last_track_id', cur.id);
        await prefs.setInt('last_position_ms', _position.inMilliseconds);
      }
      if (_activePlaylistId != null) {
        await prefs.setString('active_playlist_id', _activePlaylistId!);
      } else {
        await prefs.remove('active_playlist_id');
      }
      await prefs.setString('repeat_mode', _repeatMode.name);
      await prefs.setBool('shuffle_enabled', _shuffleEnabled);
    } catch (_) {}
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _shuffleEnabled = prefs.getBool('shuffle_enabled') ?? false;
      final repName = prefs.getString('repeat_mode') ?? 'all';
      _repeatMode = MonotonRepeatMode.values.firstWhere(
        (e) => e.name == repName,
        orElse: () => MonotonRepeatMode.all,
      );
      _language = prefs.getString('language') ?? 'id';
      _volume = prefs.getDouble('volume') ?? 0.9;
      _savedScanFolder = prefs.getString('saved_scan_folder');

      final savedJson =
          prefs.getString('saved_tracks_v1') ?? prefs.getString('downloaded_tracks_v1');
      if (savedJson != null && savedJson.isNotEmpty) {
        final decoded = jsonDecode(savedJson) as List<dynamic>;
        final restored = decoded
            .map((e) => Track.fromJson(e as Map<String, dynamic>))
            .where((t) => t.sourceType != TrackSourceType.localBytes)
            .toList();
        for (final t in restored) {
          if (!_tracks.any((existing) => existing.id == t.id)) {
            _tracks.add(t);
          }
        }
      }

      final playlistsJson = prefs.getString('playlists_v1');
      if (playlistsJson != null && playlistsJson.isNotEmpty) {
        final decoded = jsonDecode(playlistsJson) as List<dynamic>;
        _playlists.clear();
        for (final item in decoded) {
          _playlists.add(Playlist.fromJson(item as Map<String, dynamic>));
        }
      }

      final savedPlId = prefs.getString('active_playlist_id');
      if (savedPlId != null && _playlists.any((p) => p.id == savedPlId)) {
        _activePlaylistId = savedPlId;
        final pl = _playlists.firstWhere((p) => p.id == savedPlId);
        _queueIds
          ..clear()
          ..addAll(pl.trackIds);
      } else {
        _activePlaylistId = null;
        _queueIds
          ..clear()
          ..addAll(_tracks.map((t) => t.id));
      }

      final lastTrackId = prefs.getString('last_track_id');
      final lastPosMs = prefs.getInt('last_position_ms') ?? 0;
      if (lastTrackId != null) {
        final idx = _tracks.indexWhere((t) => t.id == lastTrackId);
        if (idx != -1) {
          _currentIndex = idx;
          _position = Duration(milliseconds: lastPosMs);
          _duration = _tracks[idx].duration;
          _hasPreparedCurrentTrack = false;
        }
      }
      if (_currentIndex == -1 && _tracks.isNotEmpty) {
        _currentIndex = 0;
        _hasPreparedCurrentTrack = false;
      }

      if (_useAndroidNativeFx) {
        await _androidFx.invokeMethod('setVolume', {'volume': _volume});
      } else {
        await _player.setVolume(_volume);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setLanguage(String lang) async {
    _language = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', lang);
    notifyListeners();
  }

  void setAudioQuality(String quality) {
    _audioQuality = quality;
    notifyListeners();
  }

  void setStoragePath(String path) {
    _storagePath = path;
    notifyListeners();
  }

  Future<void> _persistTracks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final toSave = _tracks
          .where((t) => t.sourceType != TrackSourceType.localBytes)
          .take(250)
          .map((t) => t.toJson())
          .toList();
      await prefs.setString('saved_tracks_v1', jsonEncode(toSave));
    } catch (_) {}
  }

  Future<void> _persistPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = _playlists.map((p) => p.toJson()).toList();
      await prefs.setString('playlists_v1', jsonEncode(encoded));
    } catch (_) {}
  }


  List<Track> getTracksForPlaylist(String playlistId) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return [];
    final pl = _playlists[idx];
    final Map<String, Track> byId = {for (final t in _tracks) t.id: t};
    final result = <Track>[];
    for (final tid in pl.trackIds) {
      final t = byId[tid];
      if (t != null) result.add(t);
    }
    return result;
  }

  bool isTrackInPlaylist(String playlistId, String trackId) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return false;
    return _playlists[idx].trackIds.contains(trackId);
  }

  Playlist createPlaylist(String name, {List<String>? initialTrackIds}) {
    final clean = name.trim().isEmpty ? 'Playlist Baru' : name.trim();
    final pl = Playlist(
      id: 'pl_${DateTime.now().millisecondsSinceEpoch}_${_random.nextInt(999)}',
      name: clean,
      trackIds: initialTrackIds != null ? List<String>.from(initialTrackIds) : [],
    );
    _playlists.add(pl);
    _persistPlaylists();
    notifyListeners();
    return pl;
  }

  void renamePlaylist(String playlistId, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) return;
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    _playlists[idx].name = clean;
    _persistPlaylists();
    notifyListeners();
  }

  void deletePlaylist(String playlistId) {
    _playlists.removeWhere((p) => p.id == playlistId);
    if (_activePlaylistId == playlistId) {
      _activePlaylistId = null;
      _queueIds
        ..clear()
        ..addAll(_tracks.map((t) => t.id));
      savePlaybackState();
    }
    _persistPlaylists();
    notifyListeners();
  }

  void addTracksToPlaylist(String playlistId, List<String> trackIds) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final pl = _playlists[idx];
    bool changed = false;
    for (final id in trackIds) {
      if (!pl.trackIds.contains(id)) {
        pl.trackIds.add(id);
        changed = true;
      }
    }
    if (changed) {
      if (_activePlaylistId == playlistId) {
        _queueIds
          ..clear()
          ..addAll(pl.trackIds);
      }
      _persistPlaylists();
      notifyListeners();
    }
  }

  void removeTrackFromPlaylist(String playlistId, String trackId) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    _playlists[idx].trackIds.remove(trackId);
    if (_activePlaylistId == playlistId) {
      _queueIds.remove(trackId);
    }
    _persistPlaylists();
    notifyListeners();
  }

  void toggleTrackInPlaylist(String playlistId, String trackId) {
    if (isTrackInPlaylist(playlistId, trackId)) {
      removeTrackFromPlaylist(playlistId, trackId);
    } else {
      addTracksToPlaylist(playlistId, [trackId]);
    }
  }

  void reorderPlaylistTrack(String playlistId, int oldIndex, int newIndex) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final ids = _playlists[idx].trackIds;
    if (oldIndex < 0 || oldIndex >= ids.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= ids.length || oldIndex == newIndex) return;
    final item = ids.removeAt(oldIndex);
    ids.insert(newIndex, item);
    if (_activePlaylistId == playlistId) {
      _queueIds
        ..clear()
        ..addAll(ids);
    }
    _persistPlaylists();
    notifyListeners();
  }


  Future<void> playById(String id, {Duration? initialPosition}) async {
    final idx = _tracks.indexWhere((t) => t.id == id);
    if (idx != -1) {
      await playAt(idx, initialPosition: initialPosition);
    }
  }

  Future<void> playTrackInContext(
    Track track, {
    List<Track>? contextTracks,
    String? playlistId,
  }) async {
    _activePlaylistId = playlistId;
    if (contextTracks != null && contextTracks.isNotEmpty) {
      _queueIds
        ..clear()
        ..addAll(contextTracks.map((t) => t.id));
    } else {
      _queueIds
        ..clear()
        ..addAll(_tracks.map((t) => t.id));
    }
    await playById(track.id);
  }

  Future<void> playList(
    List<Track> list, {
    String? playlistId,
    bool? shuffle,
    int startIndex = 0,
  }) async {
    if (list.isEmpty) return;
    if (shuffle != null && _shuffleEnabled != shuffle) {
      await setShuffle(shuffle);
    }
    _activePlaylistId = playlistId;
    _queueIds
      ..clear()
      ..addAll(list.map((t) => t.id));
    _playedInCycleIds.clear();
    _shuffleHistoryIds.clear();

    final idx = (_shuffleEnabled && startIndex == 0 && list.length > 1)
        ? _random.nextInt(list.length)
        : startIndex.clamp(0, list.length - 1);
    await playById(list[idx].id);
  }

  void addTrack(Track track, {bool playImmediately = false, String? targetPlaylistId}) {
    final existingIdx = _tracks.indexWhere((t) => t.id == track.id);
    if (existingIdx != -1) {
      _tracks[existingIdx] = track;
      if (targetPlaylistId != null) {
        addTracksToPlaylist(targetPlaylistId, [track.id]);
      }
      _persistTracks();
      if (playImmediately) {
        playAt(existingIdx);
      } else {
        notifyListeners();
      }
      return;
    }
    _tracks.insert(0, track);
    if (_currentIndex >= 0) {
      _currentIndex++;
    }
    if (_activePlaylistId == null) {
      _queueIds.insert(0, track.id);
    }
    if (targetPlaylistId != null) {
      addTracksToPlaylist(targetPlaylistId, [track.id]);
    }
    _persistTracks();
    notifyListeners();
    if (playImmediately) {
      playAt(0);
    }
  }

  void addTracks(List<Track> newTracks, {String? targetPlaylistId}) {
    final addedIds = <String>[];
    for (final t in newTracks.reversed) {
      if (!_tracks.any((existing) => existing.id == t.id)) {
        _tracks.add(t);
        if (_activePlaylistId == null) {
          _queueIds.add(t.id);
        }
      }
      addedIds.add(t.id);
    }
    if (targetPlaylistId != null && addedIds.isNotEmpty) {
      addTracksToPlaylist(targetPlaylistId, addedIds);
    }
    if (_currentIndex == -1 && _tracks.isNotEmpty) {
      _currentIndex = 0;
    }
    _persistTracks();
    notifyListeners();
  }

  Future<int> scanDeviceMusic({String? customFolder}) async {
    _isScanning = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final folder = customFolder ?? _savedScanFolder ?? prefs.getString('saved_scan_folder');
      final found = await DeviceScanner.scanDeviceAudio(customFolder: folder);
      if (found.isNotEmpty) {
        addTracks(found);
      }
      return found.length;
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<int> pickAndScanFolder() async {
    final folder = await FilePicker.platform.getDirectoryPath();
    if (folder == null || folder.isEmpty) return 0;
    _savedScanFolder = folder;
    _storagePath = folder;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_scan_folder', folder);
    return await scanDeviceMusic(customFolder: folder);
  }

  Future<int> pickLocalAudioFiles({String? targetPlaylistId}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'flac', 'm4a', 'wav', 'ogg', 'aac'],
      allowMultiple: true,
      withData: kIsWeb,
    );
    if (result == null || result.files.isEmpty) return 0;

    int added = 0;
    for (final file in result.files) {
      final bytes = file.bytes;
      final cleanName = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      ExtractedAudioMetadata meta = const ExtractedAudioMetadata();
      if (bytes != null && bytes.isNotEmpty) {
        meta = MetadataExtractor.extract(bytes, file.name);
      }

      String title = meta.title ?? cleanName;
      String artist = meta.artist ?? 'Local Audio';
      if (meta.title == null && cleanName.contains(' - ')) {
        final parts = cleanName.split(' - ');
        artist = parts.first.trim();
        title = parts.sublist(1).join(' - ').trim();
      }

      final trackId = 'local_${file.name}_${file.size}';
      final track = Track(
        id: trackId,
        title: title,
        artist: artist,
        album: meta.album ?? 'Perangkat Lokal',
        qualityBadge: meta.qualityBadge,
        sourceType: (bytes != null && kIsWeb) ? TrackSourceType.localBytes : TrackSourceType.localFile,
        pathOrUrl: kIsWeb ? null : file.path,
        audioBytes: kIsWeb ? bytes : null,
        artworkBytes: meta.artworkBytes,
        isDownloaded: false,
      );
      addTrack(track, targetPlaylistId: targetPlaylistId);
      added++;
    }
    if (_currentIndex == -1 && _tracks.isNotEmpty) {
      await playAt(0);
    }
    return added;
  }

  Future<void> playAt(int index, {Duration? initialPosition}) async {
    if (index < 0 || index >= _tracks.length) return;
    _currentIndex = index;
    _hasPreparedCurrentTrack = true;
    final track = _tracks[index];
    track.playCount++;
    if (!_playedInCycleIds.contains(track.id)) {
      _playedInCycleIds.add(track.id);
    }
    _position = initialPosition ?? Duration.zero;
    _lastSavedPosSec = _position.inSeconds;
    savePlaybackState();
    notifyListeners();

    try {
      if (_useAndroidNativeFx &&
          track.pathOrUrl != null &&
          (track.sourceType == TrackSourceType.localFile ||
              track.sourceType == TrackSourceType.networkStream)) {
        await _player.stop();
        await _androidFx.invokeMethod('play', {
          'source': track.pathOrUrl,
          'title': track.title,
          'artist': track.artist,
          'album': track.album,
          'artworkBytes': track.artworkBytes,
          'speed': _speed,
          'tapePitch': _tapePitchEnabled,
          'reverb': _reverbEnabled,
          'bassBoost': _bassBoostEnabled,
          'volume': _volume,
        });
        if (initialPosition != null && initialPosition.inMilliseconds > 500) {
          await Future.delayed(const Duration(milliseconds: 180));
          await _androidFx.invokeMethod('seekTo', {'ms': initialPosition.inMilliseconds});
        }
        notifyListeners();
        return;
      }
      await _player.stop();
      if (track.sourceType == TrackSourceType.localBytes && track.audioBytes != null) {
        await _player.play(BytesSource(track.audioBytes!));
      } else if (track.sourceType == TrackSourceType.localFile && track.pathOrUrl != null) {
        await _player.play(DeviceFileSource(track.pathOrUrl!));
      } else if (track.sourceType == TrackSourceType.networkStream && track.pathOrUrl != null) {
        await _player.play(UrlSource(track.pathOrUrl!));
      } else if (track.sourceType == TrackSourceType.bundledAsset && track.pathOrUrl != null) {
        await _player.play(AssetSource(track.pathOrUrl!));
      }
      if (initialPosition != null && initialPosition.inMilliseconds > 500) {
        await _player.seek(initialPosition);
      }
      await _player.setPlaybackRate(_speed);
      if (_useAndroidNativeFx) {
        await _androidFx.invokeMethod('setVolume', {'volume': _volume});
      } else {
        await _player.setVolume(_volume);
      }
      WebAudioFxBridge.setTapePitch(_tapePitchEnabled);
      WebAudioFxBridge.setReverb(_reverbEnabled);
      WebAudioFxBridge.setBassBoost(_bassBoostEnabled);
      for (int i = 0; i < _eqBands.length; i++) {
        WebAudioFxBridge.setEqBand(i, _eqBands[i]);
        if (_useAndroidNativeFx) {
          _androidFx.invokeMethod('setEqBand', {'index': i, 'gainDb': _eqBands[i]});
        }
      }
    } catch (e) {
      debugPrint('[AudioEngine] Play error: $e');
    }
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_tracks.isEmpty) return;
    if (_currentIndex == -1) {
      await playAt(0);
      return;
    }
    if (!_hasPreparedCurrentTrack) {
      await playAt(_currentIndex, initialPosition: _position);
      return;
    }
    if (_useAndroidNativeFx) {
      await _androidFx.invokeMethod(_isPlaying ? 'pause' : 'resume');
      savePlaybackState();
      return;
    }
    if (_isPlaying) {
      await _player.pause();
      savePlaybackState();
    } else {
      await _player.resume();
    }
  }

  Future<void> pause() async {
    if (_useAndroidNativeFx) {
      await _androidFx.invokeMethod('pause');
    } else {
      await _player.pause();
    }
    await savePlaybackState();
  }

  Future<void> seek(Duration pos) async {
    _position = pos;
    if (_hasPreparedCurrentTrack) {
      if (_useAndroidNativeFx) {
        await _androidFx.invokeMethod('seekTo', {'ms': pos.inMilliseconds});
      } else {
        await _player.seek(pos);
      }
    }
    await savePlaybackState();
    notifyListeners();
  }

  Future<void> setVolume(double v) async {
    _volume = v.clamp(0.0, 1.0);
    if (_useAndroidNativeFx) {
      await _androidFx.invokeMethod('setVolume', {'volume': _volume});
    } else {
      await _player.setVolume(_volume);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('volume', _volume);
    notifyListeners();
  }

  Future<void> duckVolume(bool duck) async {
    final target = duck ? (_volume * 0.22) : _volume;
    if (_useAndroidNativeFx) {
      await _androidFx.invokeMethod('setVolume', {'volume': target});
    } else {
      await _player.setVolume(target);
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_tracks.isEmpty) return;
    if (_repeatMode == MonotonRepeatMode.one) {
      await playAt(_currentIndex);
      return;
    }
    await nextTrack(fromAutoComplete: true);
  }

  Future<void> nextTrack({bool fromAutoComplete = false}) async {
    final queue = activeQueueTracks;
    if (queue.isEmpty) return;

    final qIdx = currentQueueIndex;

    if (queue.length == 1) {
      if (_repeatMode == MonotonRepeatMode.all || !fromAutoComplete) {
        await playById(queue.first.id);
      }
      return;
    }

    if (_shuffleEnabled) {
      final cur = currentTrack;
      if (cur != null) {
        _shuffleHistoryIds.add(cur.id);
      }
      List<Track> candidates = queue
          .where((t) => t.id != cur?.id && !_playedInCycleIds.contains(t.id))
          .toList();

      if (candidates.isEmpty) {
        if (_repeatMode == MonotonRepeatMode.off && fromAutoComplete) {
          if (_useAndroidNativeFx) {
            await _androidFx.invokeMethod('stop');
          } else {
            await _player.stop();
          }
          _isPlaying = false;
          notifyListeners();
          return;
        }
        _playedInCycleIds.clear();
        candidates = queue.where((t) => t.id != cur?.id).toList();
      }
      final nextTrackItem = candidates[_random.nextInt(candidates.length)];
      await playById(nextTrackItem.id);
    } else {
      final nextQIdx = (qIdx == -1) ? 0 : qIdx + 1;
      if (nextQIdx >= queue.length) {
        if (_repeatMode == MonotonRepeatMode.all || !fromAutoComplete) {
          await playById(queue.first.id);
        } else {
          if (_useAndroidNativeFx) {
            await _androidFx.invokeMethod('stop');
          } else {
            await _player.stop();
          }
          _isPlaying = false;
          notifyListeners();
        }
      } else {
        await playById(queue[nextQIdx].id);
      }
    }
  }

  Future<void> previousTrack() async {
    final queue = activeQueueTracks;
    if (queue.isEmpty) return;
    if (_position.inSeconds > 4) {
      await seek(Duration.zero);
      return;
    }
    if (_shuffleEnabled && _shuffleHistoryIds.isNotEmpty) {
      final prevId = _shuffleHistoryIds.removeLast();
      if (queue.any((t) => t.id == prevId)) {
        await playById(prevId);
        return;
      }
    }
    final qIdx = currentQueueIndex;
    final prevQIdx = (qIdx <= 0) ? queue.length - 1 : qIdx - 1;
    await playById(queue[prevQIdx].id);
  }

  Future<void> toggleShuffle() async {
    await setShuffle(!_shuffleEnabled);
  }

  Future<void> setShuffle(bool enabled) async {
    _shuffleEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('shuffle_enabled', _shuffleEnabled);
    notifyListeners();
  }

  void cycleMonotonRepeatMode() {
    switch (_repeatMode) {
      case MonotonRepeatMode.off:
        _repeatMode = MonotonRepeatMode.all;
        break;
      case MonotonRepeatMode.all:
        _repeatMode = MonotonRepeatMode.one;
        break;
      case MonotonRepeatMode.one:
        _repeatMode = MonotonRepeatMode.off;
        break;
    }
    savePlaybackState();
    notifyListeners();
  }

  void moveTrack(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= _tracks.length || oldIndex == newIndex) return;

    final item = _tracks.removeAt(oldIndex);
    _tracks.insert(newIndex, item);

    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex++;
    }
    if (_activePlaylistId == null) {
      _queueIds
        ..clear()
        ..addAll(_tracks.map((t) => t.id));
    }
    _persistTracks();
    notifyListeners();
  }

  void moveTrackUp(int index) {
    if (index > 0) {
      moveTrack(index, index - 1);
    }
  }

  void moveTrackDown(int index) {
    if (index < _tracks.length - 1) {
      moveTrack(index, index + 2);
    }
  }

  void moveTrackToTop(int index) {
    if (index > 0) {
      moveTrack(index, 0);
    }
  }

  void removeTrack(int index) {
    if (index < 0 || index >= _tracks.length) return;
    final removed = _tracks.removeAt(index);
    _queueIds.remove(removed.id);
    for (final pl in _playlists) {
      pl.trackIds.remove(removed.id);
    }
    _persistTracks();
    _persistPlaylists();
    if (_tracks.isEmpty) {
      _currentIndex = -1;
      if (_useAndroidNativeFx) {
        _androidFx.invokeMethod('stop');
      } else {
        _player.stop();
      }
    } else if (index == _currentIndex) {
      _currentIndex = index.clamp(0, _tracks.length - 1);
      playAt(_currentIndex);
    } else if (index < _currentIndex) {
      _currentIndex--;
    }
    notifyListeners();
  }

  void toggleFavorite(String trackId) {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx != -1) {
      _tracks[idx].isFavorite = !_tracks[idx].isFavorite;
      _persistTracks();
      notifyListeners();
    }
  }

  Future<void> setSpeed(double value, {SpeedPreset? preset}) async {
    _speed = value.clamp(0.25, 2.0);
    if (preset != null) {
      _speedPreset = preset;
    } else if ((_speed - 1.0).abs() < 0.02) {
      _speedPreset = SpeedPreset.normal;
    } else if (_speed < 0.98) {
      _speedPreset = SpeedPreset.slowed;
    } else {
      _speedPreset = SpeedPreset.spedUp;
    }
    try {
      if (_useAndroidNativeFx) {
        await _androidFx.invokeMethod('setSpeedAndPitch', {'speed': _speed, 'tapePitch': _tapePitchEnabled});
      } else {
        await _player.setPlaybackRate(_speed);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> activateSlowedReverb({double speed = 0.88}) async {
    _tapePitchEnabled = true;
    _reverbEnabled = true;
    WebAudioFxBridge.setTapePitch(true);
    WebAudioFxBridge.setReverb(true);
    if (_useAndroidNativeFx) {
      await _androidFx.invokeMethod('setReverb', {'enabled': true});
    }
    await setSpeed(speed, preset: SpeedPreset.slowed);
  }

  void setTapePitch(bool enabled) {
    _tapePitchEnabled = enabled;
    WebAudioFxBridge.setTapePitch(enabled);
    if (_useAndroidNativeFx) {
      _androidFx.invokeMethod('setSpeedAndPitch', {'speed': _speed, 'tapePitch': enabled});
    }
    notifyListeners();
  }

  void setReverb(bool enabled) {
    _reverbEnabled = enabled;
    WebAudioFxBridge.setReverb(enabled);
    if (_useAndroidNativeFx) {
      _androidFx.invokeMethod('setReverb', {'enabled': enabled});
    }
    notifyListeners();
  }

  void setBassBoost(bool enabled) {
    _bassBoostEnabled = enabled;
    WebAudioFxBridge.setBassBoost(enabled);
    if (_useAndroidNativeFx) {
      _androidFx.invokeMethod('setBassBoost', {'enabled': enabled});
    }
    notifyListeners();
  }

  void setEqBand(int index, double gainDb) {
    if (index < 0 || index >= _eqBands.length) return;
    _eqBands[index] = gainDb.clamp(-12.0, 12.0);
    WebAudioFxBridge.setEqBand(index, _eqBands[index]);
    if (_useAndroidNativeFx) {
      _androidFx.invokeMethod('setEqBand', {'index': index, 'gainDb': _eqBands[index]});
    }
    notifyListeners();
  }

  void applyEqPreset(String presetName) {
    switch (presetName) {
      case 'Slowed + Reverb':
        _eqBands.setAll(0, [3.5, 2.0, -1.0, -2.0, -1.5]);
        setReverb(true);
        setBassBoost(true);
        setSpeed(0.88, preset: SpeedPreset.slowed);
        break;
      case 'Basshead':
        _eqBands.setAll(0, [8.0, 5.5, 0.0, 1.5, 2.5]);
        setBassBoost(true);
        break;
      case 'Nightcore':
        _eqBands.setAll(0, [1.5, 0.5, 2.0, 4.0, 5.0]);
        setReverb(false);
        setBassBoost(false);
        setSpeed(1.22, preset: SpeedPreset.spedUp);
        break;
      default:
        _eqBands.setAll(0, [0.0, 0.0, 0.0, 0.0, 0.0]);
        setReverb(false);
        setBassBoost(false);
        setSpeed(1.0, preset: SpeedPreset.normal);
        break;
    }
    for (int i = 0; i < _eqBands.length; i++) {
      WebAudioFxBridge.setEqBand(i, _eqBands[i]);
      if (_useAndroidNativeFx) {
        _androidFx.invokeMethod('setEqBand', {'index': i, 'gainDb': _eqBands[i]});
      }
    }
    notifyListeners();
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepMinutesRemaining = minutes;
    if (minutes <= 0) {
      notifyListeners();
      return;
    }
    _sleepTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _sleepMinutesRemaining--;
      if (_sleepMinutesRemaining <= 0) {
        timer.cancel();
        pause();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  static Uint8List? decodeBase64Artwork(String? b64) {
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _player.dispose();
    super.dispose();
  }
}
