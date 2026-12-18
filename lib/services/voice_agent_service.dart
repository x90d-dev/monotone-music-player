import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'audio_engine.dart';
import 'music_download_service.dart';

enum VoiceAgentState {
  idle,
  greeting,
  listening,
  processing,
  downloading,
  completed,
  notFound,
}

class VoiceAgentService extends ChangeNotifier {
  final SpeechToText _speech = SpeechToText();
  final AudioPlayer _voicePlayer = AudioPlayer();
  final MusicDownloadService _downloadService = MusicDownloadService();

  bool _speechAvailable = false;
  VoiceAgentState _state = VoiceAgentState.idle;
  String _transcript = '';
  String _statusMessage = 'Ketuk mikrofon untuk mulai bicara';
  int _downloadProgress = 0;
  String _activeVoiceAsset = '';
  bool _backendOnline = false;

  Future<void> _voiceSerialQueue = Future.value();

  VoiceAgentService() {
    _checkBackend();
  }

  MusicDownloadService get downloadService => _downloadService;
  VoiceAgentState get state => _state;
  String get transcript => _transcript;
  String get statusMessage => _statusMessage;
  int get downloadProgress => _downloadProgress;
  String get activeVoiceAsset => _activeVoiceAsset;
  bool get backendOnline => _backendOnline;
  bool get isBusy =>
      _state == VoiceAgentState.listening ||
      _state == VoiceAgentState.downloading ||
      _state == VoiceAgentState.greeting;

  Future<void> _checkBackend() async {
    _backendOnline = await _downloadService.isBackendOnline();
    notifyListeners();
  }

  Future<void> refreshBackendAndLibrary(AudioEngine engine) async {
    _backendOnline = await _downloadService.isBackendOnline();
    if (_backendOnline) {
      final downloaded = await _downloadService.fetchDownloadedTracks();
      if (downloaded.isNotEmpty) {
        engine.addTracks(downloaded);
      }
    }
    notifyListeners();
  }

  Future<void> _playAgentMp3(String assetFilename, AudioEngine engine) {
    final completer = Completer<void>();
    _voiceSerialQueue = _voiceSerialQueue.then((_) async {
      _activeVoiceAsset = assetFilename;
      notifyListeners();
      try {
        await engine.duckVolume(true);
        await _voicePlayer.stop();
        await _voicePlayer.setVolume(1.0);
        await _voicePlayer.play(AssetSource('audio/$assetFilename'));
        await _voicePlayer.onPlayerComplete.first.timeout(
          const Duration(seconds: 12),
          onTimeout: () {},
        );
      } catch (e) {
        debugPrint('[VoiceAgent] MP3 play error ($assetFilename): $e');
      } finally {
        await engine.duckVolume(false);
        if (!completer.isCompleted) completer.complete();
      }
    });
    return completer.future;
  }

  Future<void> startVoiceSession(AudioEngine engine) async {
    if (_state == VoiceAgentState.listening) {
      await stopListening(engine);
      return;
    }

    _transcript = '';
    _downloadProgress = 0;
    _state = VoiceAgentState.greeting;
    _statusMessage = 'Menyapa... (wake_greeting.mp3)';
    notifyListeners();

    await _playAgentMp3('wake_greeting.mp3', engine);

    try {
      _speechAvailable = await _speech.initialize(
        onError: (err) {
          debugPrint('[SpeechToText] Error: ${err.errorMsg}');
          if (_state == VoiceAgentState.listening) {
            _statusMessage = 'Mikrofon tidak menangkap suara. Coba lagi atau ketik judul lagu.';
            _state = VoiceAgentState.idle;
            notifyListeners();
          }
        },
        onStatus: (status) {
          if (status == 'done' && _state == VoiceAgentState.listening) {
            _processTranscript(engine);
          }
        },
      );
    } catch (_) {
      _speechAvailable = false;
    }

    if (!_speechAvailable) {
      _state = VoiceAgentState.idle;
      _statusMessage = 'Izin mikrofon belum aktif. Gunakan kolom perintah teks di bawah.';
      notifyListeners();
      return;
    }

    _state = VoiceAgentState.listening;
    _statusMessage = 'Mendengarkan... Katakan judul lagu atau perintah';
    notifyListeners();

    await _speech.listen(
      localeId: engine.language == 'en' ? 'en_US' : 'id_ID',
      listenMode: ListenMode.dictation,
      partialResults: true,
      pauseFor: const Duration(seconds: 3),
      listenFor: const Duration(seconds: 20),
      onResult: (result) {
        _transcript = result.recognizedWords;
        notifyListeners();
        if (result.finalResult && _transcript.trim().isNotEmpty) {
          _processTranscript(engine);
        }
      },
    );
  }

  Future<void> stopListening(AudioEngine engine) async {
    await _speech.stop();
    if (_transcript.trim().isNotEmpty) {
      await _processTranscript(engine);
    } else {
      _state = VoiceAgentState.idle;
      _statusMessage = 'Ketuk mikrofon untuk mulai bicara';
      notifyListeners();
    }
  }

  Future<void> executeTextCommand(String command, AudioEngine engine) async {
    _transcript = command.trim();
    if (_transcript.isEmpty) return;
    await _processTranscript(engine);
  }

  Future<void> _processTranscript(AudioEngine engine) async {
    if (_state == VoiceAgentState.processing || _state == VoiceAgentState.downloading) {
      return;
    }
    try {
      await _speech.stop();
    } catch (_) {}

    final raw = _transcript.trim();
    final lower = raw.toLowerCase();
    _state = VoiceAgentState.processing;
    notifyListeners();

    if (lower.contains('slowed') ||
        lower.contains('reverb') ||
        lower.contains('lambat') ||
        lower.contains('pelan')) {
      final wantsDownloadToo = lower.contains('download') ||
          lower.contains('unduh') ||
          lower.contains('cari');
      await _playAgentMp3('mode_slowed.mp3', engine);
      await engine.activateSlowedReverb(speed: 0.88);
      if (!wantsDownloadToo) {
        _state = VoiceAgentState.completed;
        _statusMessage = 'Mode Slowed + Reverb diaktifkan (0.88x).';
        notifyListeners();
        return;
      }
    }

    if (lower == 'normal' || lower.contains('kecepatan normal') || lower.contains('reset speed')) {
      await engine.setSpeed(1.0, preset: SpeedPreset.normal);
      engine.setReverb(false);
      _state = VoiceAgentState.completed;
      _statusMessage = 'Kecepatan dikembalikan ke Normal 1.0x.';
      notifyListeners();
      return;
    }

    if (lower.contains('sped up') || lower.contains('nightcore') || lower.contains('percepat')) {
      await engine.setSpeed(1.20, preset: SpeedPreset.spedUp);
      _state = VoiceAgentState.completed;
      _statusMessage = 'Mode Sped Up 1.20x diaktifkan.';
      notifyListeners();
      return;
    }

    if (lower.contains('berurutan') ||
        lower.contains('urut') ||
        lower.contains('sequential') ||
        lower.contains('matikan acak')) {
      await engine.setShuffle(false);
      _state = VoiceAgentState.completed;
      _statusMessage = 'Mode putar diubah ke Berurutan (1, 2, 3...).';
      notifyListeners();
      return;
    }

    if (lower.contains('acak') || lower.contains('random') || lower.contains('shuffle')) {
      await engine.setShuffle(true);
      await engine.nextTrack();
      _state = VoiceAgentState.completed;
      _statusMessage = 'Mode putar diubah ke Acak (Random).';
      notifyListeners();
      return;
    }

    if (lower == 'next' || lower.contains('lanjut') || lower.contains('berikutnya')) {
      await engine.nextTrack();
      _state = VoiceAgentState.completed;
      _statusMessage = 'Melompat ke lagu berikutnya.';
      notifyListeners();
      return;
    }

    if (lower == 'pause' || lower == 'stop' || lower.contains('berhenti') || lower.contains('jeda')) {
      await engine.pause();
      _state = VoiceAgentState.completed;
      _statusMessage = 'Musik dijeda.';
      notifyListeners();
      return;
    }

    String query = raw
        .replaceAll(
          RegExp(
            r'\b(tolong|coba|dong|ya|agen|monoton|download|unduh|carikan|cari|putarkan|putar|mainkan|lagu|musik|song|music|versi|version)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (query.isEmpty) query = raw;

    _state = VoiceAgentState.downloading;
    _downloadProgress = 10;
    _statusMessage = 'Mengunduh: $query';
    notifyListeners();

    final downloadingVoiceFuture = _playAgentMp3('downloading.mp3', engine);

    await for (final event in _downloadService.downloadSong(query)) {
      _downloadProgress = event.progress;
      _statusMessage = event.message;
      notifyListeners();

      if (event.status == 'completed' && event.track != null) {
        engine.addTrack(
          event.track!,
          playImmediately: false,
          targetPlaylistId: engine.activePlaylistId,
        );

        await downloadingVoiceFuture;

        _statusMessage = 'Unduhan selesai! Agen berbicara...';
        notifyListeners();
        await _playAgentMp3('download_complete.mp3', engine);

        _state = VoiceAgentState.completed;
        _statusMessage = 'Memutar: ${event.track!.title}';
        notifyListeners();
        await engine.playById(event.track!.id);
        return;
      }

      if (event.status == 'not_found' || event.status == 'error') {
        await downloadingVoiceFuture;
        _state = VoiceAgentState.notFound;
        _statusMessage = event.message;
        notifyListeners();
        await _playAgentMp3('not_found.mp3', engine);
        return;
      }
    }
  }

  @override
  void dispose() {
    _voicePlayer.dispose();
    super.dispose();
  }
}
