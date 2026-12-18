import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const Map<String, String> _downloadHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
  'Accept': '*/*',
};

Future<Directory> _getDownloadDir() async {
  try {
    final baseDir = await getApplicationDocumentsDirectory();
    final dlDir = Directory('${baseDir.path}${Platform.pathSeparator}MonotonDownloads');
    if (!await dlDir.exists()) {
      await dlDir.create(recursive: true);
    }
    return dlDir;
  } catch (_) {
    final tempDir = await getTemporaryDirectory();
    final dlDir = Directory('${tempDir.path}${Platform.pathSeparator}MonotonDownloads');
    if (!await dlDir.exists()) {
      await dlDir.create(recursive: true);
    }
    return dlDir;
  }
}

String _safeFileName(String title) {
  final safe = title.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '').trim();
  if (safe.isEmpty) return 'track_${DateTime.now().millisecondsSinceEpoch}';
  return safe.length > 80 ? safe.substring(0, 80).trim() : safe;
}

Future<String?> savePlatformAudio(String url, String title) async {
  try {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url))..headers.addAll(_downloadHeaders);
      final streamed = await client.send(req).timeout(const Duration(seconds: 30));
      if (streamed.statusCode < 200 || streamed.statusCode >= 400) {
        debugPrint('[LocalSaver] HTTP ${streamed.statusCode} for $url');
        return null;
      }

      final contentType = (streamed.headers['content-type'] ?? '').toLowerCase();
      if (contentType.contains('text/html') || contentType.contains('application/json')) {
        debugPrint('[LocalSaver] Rejected non-audio content-type: $contentType');
        return null;
      }

      String ext = '.m4a';
      if (url.toLowerCase().contains('.mp3') || contentType.contains('mpeg')) {
        ext = '.mp3';
      } else if (url.toLowerCase().contains('.webm') || contentType.contains('webm')) {
        ext = '.webm';
      } else if (url.toLowerCase().contains('.ogg') || contentType.contains('ogg')) {
        ext = '.ogg';
      }

      final dlDir = await _getDownloadDir();
      final name = _safeFileName(title);
      final file = File('${dlDir.path}${Platform.pathSeparator}$name$ext');
      final sink = file.openWrite();
      int total = 0;

      try {
        await for (final chunk in streamed.stream.timeout(const Duration(seconds: 90))) {
          sink.add(chunk);
          total += chunk.length;
        }
        await sink.flush();
        await sink.close();
      } catch (e) {
        await sink.close();
        if (await file.exists()) await file.delete();
        debugPrint('[LocalSaver] Stream write error: $e');
        return null;
      }

      if (total < 2048) {
        if (await file.exists()) await file.delete();
        debugPrint('[LocalSaver] File too small ($total bytes), rejected.');
        return null;
      }

      return file.path;
    } finally {
      client.close();
    }
  } catch (e) {
    debugPrint('[LocalSaver] savePlatformAudio error: $e');
    return null;
  }
}

Future<String?> savePlatformBytes(Uint8List bytes, String title, {String ext = '.m4a'}) async {
  try {
    if (bytes.length < 2048) return null;
    final dlDir = await _getDownloadDir();
    final name = _safeFileName(title);
    final file = File('${dlDir.path}${Platform.pathSeparator}$name$ext');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (e) {
    debugPrint('[LocalSaver] savePlatformBytes error: $e');
    return null;
  }
}

Future<String?> savePlatformStream(
  Stream<List<int>> stream,
  int totalBytes,
  String title, {
  String ext = '.m4a',
  void Function(int received, int total)? onProgress,
}) async {
  File? file;
  IOSink? sink;
  try {
    final dlDir = await _getDownloadDir();
    final name = _safeFileName(title);
    file = File('${dlDir.path}${Platform.pathSeparator}$name$ext');
    sink = file.openWrite();
    int received = 0;
    await for (final chunk in stream.timeout(const Duration(seconds: 90))) {
      sink.add(chunk);
      received += chunk.length;
      if (onProgress != null) {
        onProgress(received, totalBytes);
      }
    }
    await sink.flush();
    await sink.close();
    sink = null;

    if (received < 2048) {
      if (await file.exists()) await file.delete();
      debugPrint('[LocalSaver] Stream too small ($received bytes), rejected.');
      return null;
    }
    return file.path;
  } catch (e) {
    debugPrint('[LocalSaver] savePlatformStream error: $e');
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (file != null && await file.exists()) await file.delete();
    } catch (_) {}
    return null;
  }
}

Future<Uint8List?> fetchImageBytes(String? url) async {
  if (url == null || url.isEmpty) return null;
  try {
    final resp = await http
        .get(Uri.parse(url), headers: _downloadHeaders)
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
      return resp.bodyBytes;
    }
  } catch (_) {}
  return null;
}
