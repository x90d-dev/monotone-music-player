import '../models/track.dart';

Future<List<Track>> scanPlatformDeviceAudio({String? customFolder}) async {
  return [];
}

Future<bool> hasPlatformFullStoragePermission() async => true;

Future<bool> requestPlatformFullStoragePermission() async => true;
