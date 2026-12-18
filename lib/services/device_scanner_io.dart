import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/track.dart';
import 'metadata_extractor.dart';

const _supportedAudioExts = {'.mp3', '.flac', '.m4a', '.wav', '.ogg', '.aac', '.opus'};
const _permChannel = MethodChannel('monoton/permissions');

Future<bool> _ensureAndroidAudioPermission() async {
  if (!Platform.isAndroid) return true;
  try {
    final granted = await _permChannel.invokeMethod<bool>('requestAudioPermission');
    return granted ?? false;
  } catch (_) {
    return false;
  }
}

Future<bool> hasPlatformFullStoragePermission() async {
  if (!Platform.isAndroid) return true;
  try {
    return await _permChannel.invokeMethod<bool>('hasFullStoragePermission') ?? true;
  } catch (_) {
    return true;
  }
}

Future<bool> requestPlatformFullStoragePermission() async {
  if (!Platform.isAndroid) return true;
  try {
    await _ensureAndroidAudioPermission();
    return await _permChannel.invokeMethod<bool>('requestFullStoragePermission') ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> _collectAudioFilesSafe(
  Directory dir,
  List<File> out,
  int maxFiles, {
  int depth = 0,
}) async {
  if (out.length >= maxFiles || depth > 5) return;
  try {
    if (!await dir.exists()) return;
    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (out.length >= maxFiles) break;
      if (entity is File) {
        final lower = entity.path.toLowerCase();
        final dot = lower.lastIndexOf('.');
        if (dot != -1 && _supportedAudioExts.contains(lower.substring(dot))) {
          out.add(entity);
        }
      } else if (entity is Directory) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('.') || name == 'Android') continue;
        await _collectAudioFilesSafe(entity, out, maxFiles, depth: depth + 1);
      }
    }
  } catch (_) {
  }
}

Future<ExtractedAudioMetadata> _safeExtractHeader(File file, String fileName) async {
  final dot = fileName.lastIndexOf('.');
  final badge = dot != -1 ? fileName.substring(dot + 1).toUpperCase() : 'MP3';
  try {
    final length = await file.length();
    final readLimit = length < 2 * 1024 * 1024 ? length : 2 * 1024 * 1024;
    final raf = await file.open(mode: FileMode.read);
    final headerBytes = await raf.read(readLimit);
    await raf.close();
    return MetadataExtractor.extract(Uint8List.fromList(headerBytes), fileName);
  } catch (_) {
    return ExtractedAudioMetadata(qualityBadge: badge);
  }
}

Future<List<Track>> scanPlatformDeviceAudio({String? customFolder}) async {
  final seenPaths = <String>{};
  final tracks = <Track>[];

  if (Platform.isAndroid) {
    await _ensureAndroidAudioPermission();

    try {
      final rawList = await _permChannel.invokeMethod<List<dynamic>>('scanMediaStoreAudio');
      if (rawList != null) {
        int artExtractedCount = 0;
        for (final item in rawList) {
          final m = Map<dynamic, dynamic>.from(item as Map);
          final path = (m['path'] as String?) ?? '';
          final playSource = (m['playSource'] as String?) ?? path;
          if (playSource.isEmpty) continue;

          final dedupKey = path.isNotEmpty ? path : playSource;
          if (seenPaths.contains(dedupKey)) continue;
          seenPaths.add(dedupKey);

          String title = (m['title'] as String?) ?? 'Untitled';
          String artist = (m['artist'] as String?) ?? 'Perangkat Lokal';
          String album = (m['album'] as String?) ?? 'Musik Perangkat';
          String badge = (m['badge'] as String?) ?? 'MP3';
          final durMs = (m['durationMs'] as int?) ?? 0;

          Uint8List? artworkBytes;
          if (path.isNotEmpty && artExtractedCount < 60) {
            final file = File(path);
            final fileName = path.split(Platform.pathSeparator).last;
            final meta = await _safeExtractHeader(file, fileName);
            if (meta.title != null && meta.title!.isNotEmpty) title = meta.title!;
            if (meta.artist != null && meta.artist!.isNotEmpty) artist = meta.artist!;
            if (meta.album != null && meta.album!.isNotEmpty) album = meta.album!;
            badge = meta.qualityBadge;
            artworkBytes = meta.artworkBytes;
            if (artworkBytes != null) artExtractedCount++;
          }

          tracks.add(
            Track(
              id: (m['id'] as String?) ?? 'dev_${dedupKey.hashCode}',
              title: title,
              artist: artist,
              album: album,
              duration: durMs > 0 ? Duration(milliseconds: durMs) : const Duration(minutes: 3, seconds: 30),
              qualityBadge: badge,
              sourceType: TrackSourceType.localFile,
              pathOrUrl: playSource,
              artworkBytes: artworkBytes,
              isDownloaded: playSource.contains('MonotonDownloads'),
            ),
          );
          if (tracks.length >= 300) break;
        }
      }
    } catch (_) {}
  }

  final dirsToScan = <Directory>[];
  if (customFolder != null && customFolder.isNotEmpty) {
    dirsToScan.add(Directory(customFolder));
  }

  try {
    final docDir = await getApplicationDocumentsDirectory();
    dirsToScan.add(Directory('${docDir.path}${Platform.pathSeparator}MonotonDownloads'));
  } catch (_) {}

  if (Platform.isAndroid) {
    dirsToScan.addAll([
      Directory('/storage/emulated/0/Music'),
      Directory('/storage/emulated/0/Download'),
      Directory('/storage/emulated/0/Downloads'),
      Directory('/storage/emulated/0/Audio'),
      Directory('/storage/emulated/0/Monoton'),
      Directory('/storage/emulated/0/Documents'),
    ]);
    try {
      final extDirs = await getExternalStorageDirectories();
      if (extDirs != null) {
        dirsToScan.addAll(extDirs);
      }
    } catch (_) {}
  } else if (Platform.isWindows) {
    final home = Platform.environment['USERPROFILE'] ?? '';
    if (home.isNotEmpty) {
      dirsToScan.addAll([
        Directory('$home\\Music'),
        Directory('$home\\Downloads'),
      ]);
    }
  } else {
    final home = Platform.environment['HOME'] ?? '';
    if (home.isNotEmpty) {
      dirsToScan.addAll([
        Directory('$home/Music'),
        Directory('$home/Downloads'),
      ]);
    }
  }

  final collectedFiles = <File>[];
  for (final dir in dirsToScan) {
    await _collectAudioFilesSafe(dir, collectedFiles, 300 - tracks.length);
    if (tracks.length + collectedFiles.length >= 300) break;
  }

  for (final file in collectedFiles) {
    final path = file.path;
    if (seenPaths.contains(path)) continue;
    seenPaths.add(path);

    final fileName = path.split(Platform.pathSeparator).last;
    final cleanName = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    final meta = await _safeExtractHeader(file, fileName);

    String title = meta.title ?? cleanName;
    String artist = meta.artist ?? 'Perangkat Lokal';
    if (meta.title == null && cleanName.contains(' - ')) {
      final parts = cleanName.split(' - ');
      artist = parts.first.trim();
      title = parts.sublist(1).join(' - ').trim();
    }

    tracks.add(
      Track(
        id: 'dev_${path.hashCode}',
        title: title,
        artist: artist,
        album: meta.album ?? 'Musik Perangkat',
        qualityBadge: meta.qualityBadge,
        sourceType: TrackSourceType.localFile,
        pathOrUrl: path,
        artworkBytes: meta.artworkBytes,
        isDownloaded: path.contains('MonotonDownloads'),
      ),
    );
    if (tracks.length >= 300) break;
  }

  return tracks;
}
