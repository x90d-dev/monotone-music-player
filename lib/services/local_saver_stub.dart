import 'dart:typed_data';
import 'package:http/http.dart' as http;

Future<String?> savePlatformAudio(String url, String title) async {
  return null;
}

Future<String?> savePlatformBytes(Uint8List bytes, String title, {String ext = '.m4a'}) async {
  return null;
}

Future<String?> savePlatformStream(
  Stream<List<int>> stream,
  int totalBytes,
  String title, {
  String ext = '.m4a',
  void Function(int received, int total)? onProgress,
}) async {
  return null;
}

Future<Uint8List?> fetchImageBytes(String? url) async {
  if (url == null || url.isEmpty) return null;
  try {
    final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
    if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
      return resp.bodyBytes;
    }
  } catch (_) {}
  return null;
}
