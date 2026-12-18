import 'dart:convert';
import 'dart:typed_data';

enum TrackSourceType {
  localBytes,
  localFile,
  networkStream,
  bundledAsset,
}

class Track {
  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final String qualityBadge;
  final TrackSourceType sourceType;
  final String? pathOrUrl;
  final Uint8List? audioBytes;
  final Uint8List? artworkBytes;
  final String? artworkUrl;
  final bool isDownloaded;
  bool isFavorite;
  int playCount;
  final DateTime addedAt;

  Track({
    required this.id,
    required this.title,
    required this.artist,
    this.album = 'Monoton Library',
    this.duration = const Duration(minutes: 3, seconds: 30),
    this.qualityBadge = 'MP3 320K',
    required this.sourceType,
    this.pathOrUrl,
    this.audioBytes,
    this.artworkBytes,
    this.artworkUrl,
    this.isDownloaded = false,
    this.isFavorite = false,
    this.playCount = 0,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  Track copyWith({
    String? title,
    String? artist,
    String? album,
    Duration? duration,
    String? qualityBadge,
    TrackSourceType? sourceType,
    String? pathOrUrl,
    Uint8List? artworkBytes,
    String? artworkUrl,
    bool? isFavorite,
    bool? isDownloaded,
    int? playCount,
  }) {
    return Track(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      qualityBadge: qualityBadge ?? this.qualityBadge,
      sourceType: sourceType ?? this.sourceType,
      pathOrUrl: pathOrUrl ?? this.pathOrUrl,
      audioBytes: audioBytes,
      artworkBytes: artworkBytes ?? this.artworkBytes,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
      addedAt: addedAt,
    );
  }

  Map<String, dynamic> toJson() {
    String? artB64;
    if (artworkBytes != null && artworkBytes!.length <= 250 * 1024) {
      artB64 = base64Encode(artworkBytes!);
    }
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'album': album,
      'durationMs': duration.inMilliseconds,
      'qualityBadge': qualityBadge,
      'sourceType': sourceType.name,
      'pathOrUrl': pathOrUrl,
      'artworkB64': artB64,
      'artworkUrl': artworkUrl,
      'isDownloaded': isDownloaded,
      'isFavorite': isFavorite,
      'playCount': playCount,
      'addedAt': addedAt.toIso8601String(),
    };
  }

  factory Track.fromJson(Map<String, dynamic> json) {
    Uint8List? artBytes;
    final b64 = json['artworkB64'] as String?;
    if (b64 != null && b64.isNotEmpty) {
      try {
        artBytes = base64Decode(b64);
      } catch (_) {}
    }
    final srcName = json['sourceType'] as String? ?? 'networkStream';
    final srcType = TrackSourceType.values.firstWhere(
      (e) => e.name == srcName,
      orElse: () => TrackSourceType.networkStream,
    );
    return Track(
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Untitled',
      artist: json['artist'] as String? ?? 'Unknown Artist',
      album: json['album'] as String? ?? 'Monoton Library',
      duration: Duration(milliseconds: (json['durationMs'] as int?) ?? 210000),
      qualityBadge: json['qualityBadge'] as String? ?? 'MP3 320K',
      sourceType: srcType,
      pathOrUrl: json['pathOrUrl'] as String?,
      artworkBytes: artBytes,
      artworkUrl: json['artworkUrl'] as String?,
      isDownloaded: json['isDownloaded'] as bool? ?? true,
      isFavorite: json['isFavorite'] as bool? ?? false,
      playCount: json['playCount'] as int? ?? 0,
      addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class Playlist {
  final String id;
  String name;
  final List<String> trackIds;
  final DateTime createdAt;

  Playlist({
    required this.id,
    required this.name,
    List<String>? trackIds,
    DateTime? createdAt,
  })  : trackIds = trackIds ?? [],
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trackIds': trackIds,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Playlist.fromJson(Map<String, dynamic> json) {
    final rawIds = (json['trackIds'] as List?) ?? [];
    return Playlist(
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? 'Playlist',
      trackIds: rawIds.map((e) => e.toString()).toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
