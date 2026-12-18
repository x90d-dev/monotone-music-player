import '../models/track.dart';
import 'device_scanner_stub.dart'
    if (dart.library.io) 'device_scanner_io.dart';

class DeviceScanner {
  static Future<List<Track>> scanDeviceAudio({String? customFolder}) {
    return scanPlatformDeviceAudio(customFolder: customFolder);
  }

  static Future<bool> hasFullStoragePermission() {
    return hasPlatformFullStoragePermission();
  }

  static Future<bool> requestFullStoragePermission() {
    return requestPlatformFullStoragePermission();
  }
}
