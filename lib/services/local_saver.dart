import 'dart:typed_data';
import 'local_saver_stub.dart'
    if (dart.library.io) 'local_saver_io.dart';

class LocalDownloadSaver {
  static Future<String?> saveRemoteAudioToDevice(String url, String title) {
    return savePlatformAudio(url, title);
  }

  static Future<String?> saveAudioStreamToDevice(
    Stream<List<int>> stream,
    int totalBytes,
    String title, {
    String ext = '.m4a',
    void Function(int received, int total)? onProgress,
  }) {
    return savePlatformStream(
      stream,
      totalBytes,
      title,
      ext: ext,
      onProgress: onProgress,
    );
  }

  static Future<Uint8List?> downloadImageBytes(String? url) {
    return fetchImageBytes(url);
  }
}
