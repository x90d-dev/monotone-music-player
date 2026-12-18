import 'dart:convert';
import 'dart:typed_data';

class ExtractedAudioMetadata {
  final String? title;
  final String? artist;
  final String? album;
  final Uint8List? artworkBytes;
  final String qualityBadge;

  const ExtractedAudioMetadata({
    this.title,
    this.artist,
    this.album,
    this.artworkBytes,
    this.qualityBadge = 'MP3',
  });
}

class MetadataExtractor {
  static ExtractedAudioMetadata extract(Uint8List bytes, String filename) {
    final ext = filename.split('.').last.toUpperCase();
    if (bytes.length < 16) {
      return ExtractedAudioMetadata(qualityBadge: ext);
    }

    if (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
      return _parseId3v2(bytes, ext);
    }

    if (bytes[0] == 0x66 && bytes[1] == 0x4C && bytes[2] == 0x61 && bytes[3] == 0x43) {
      return _parseFlac(bytes);
    }

    if (bytes.length > 8 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return _parseMp4(bytes, ext);
    }

    return ExtractedAudioMetadata(qualityBadge: ext);
  }

  static ExtractedAudioMetadata _parseId3v2(Uint8List bytes, String ext) {
    final majorVersion = bytes[3];
    final flags = bytes[5];
    final tagSize = _readSyncSafeInt(bytes, 6);
    int offset = 10;

    if ((flags & 0x40) != 0 && offset + 4 <= bytes.length) {
      final extSize = majorVersion == 4
          ? _readSyncSafeInt(bytes, offset)
          : _readUint32BE(bytes, offset);
      offset += (majorVersion == 4 ? extSize : extSize + 4);
    }

    final end = (10 + tagSize).clamp(0, bytes.length);
    String? title;
    String? artist;
    String? album;
    Uint8List? artwork;

    while (offset < end) {
      if (majorVersion == 2) {
        if (offset + 6 > end) break;
        final frameId = latin1.decode(bytes.sublist(offset, offset + 3), allowInvalid: true);
        if (frameId.trim().isEmpty || bytes[offset] == 0) break;
        final frameSize = (bytes[offset + 3] << 16) | (bytes[offset + 4] << 8) | bytes[offset + 5];
        offset += 6;
        if (frameSize <= 0 || offset + frameSize > end) break;
        final payload = bytes.sublist(offset, offset + frameSize);
        if (frameId == 'TT2') title = _decodeId3Text(payload);
        if (frameId == 'TP1') artist = _decodeId3Text(payload);
        if (frameId == 'TAL') album = _decodeId3Text(payload);
        if (frameId == 'PIC' && artwork == null) artwork = _decodePicV2(payload);
        offset += frameSize;
      } else {
        if (offset + 10 > end) break;
        final frameId = latin1.decode(bytes.sublist(offset, offset + 4), allowInvalid: true);
        if (frameId.trim().isEmpty || bytes[offset] == 0) break;
        final frameSize = majorVersion == 4
            ? _readSyncSafeInt(bytes, offset + 4)
            : _readUint32BE(bytes, offset + 4);
        offset += 10;
        if (frameSize <= 0 || offset + frameSize > end) break;
        final payload = bytes.sublist(offset, offset + frameSize);
        if (frameId == 'TIT2') title = _decodeId3Text(payload);
        if (frameId == 'TPE1') artist = _decodeId3Text(payload);
        if (frameId == 'TALB') album = _decodeId3Text(payload);
        if (frameId == 'APIC' && artwork == null) artwork = _decodeApic(payload);
        offset += frameSize;
      }
    }

    return ExtractedAudioMetadata(
      title: title?.isNotEmpty == true ? title : null,
      artist: artist?.isNotEmpty == true ? artist : null,
      album: album?.isNotEmpty == true ? album : null,
      artworkBytes: artwork,
      qualityBadge: ext == 'MP3' ? 'MP3 320K' : ext,
    );
  }

  static ExtractedAudioMetadata _parseFlac(Uint8List bytes) {
    int offset = 4;
    Uint8List? artwork;
    String? title;
    String? artist;
    String? album;

    while (offset + 4 <= bytes.length) {
      final header = bytes[offset];
      final isLast = (header & 0x80) != 0;
      final blockType = header & 0x7F;
      final length = (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3];
      offset += 4;
      if (offset + length > bytes.length) break;

      if (blockType == 6 && artwork == null) {
        int p = offset;
        if (p + 32 <= offset + length) {
          p += 4;
          final mimeLen = _readUint32BE(bytes, p);
          p += 4 + mimeLen;
          if (p + 4 <= offset + length) {
            final descLen = _readUint32BE(bytes, p);
            p += 4 + descLen + 16;
            if (p + 4 <= offset + length) {
              final dataLen = _readUint32BE(bytes, p);
              p += 4;
              if (dataLen > 0 && p + dataLen <= offset + length) {
                artwork = bytes.sublist(p, p + dataLen);
              }
            }
          }
        }
      } else if (blockType == 4) {
        int p = offset;
        if (p + 4 <= offset + length) {
          final vendorLen = _readUint32LE(bytes, p);
          p += 4 + vendorLen;
          if (p + 4 <= offset + length) {
            final count = _readUint32LE(bytes, p);
            p += 4;
            for (int i = 0; i < count && p + 4 <= offset + length; i++) {
              final itemLen = _readUint32LE(bytes, p);
              p += 4;
              if (p + itemLen > offset + length) break;
              final entry = utf8.decode(bytes.sublist(p, p + itemLen), allowMalformed: true);
              p += itemLen;
              final eq = entry.indexOf('=');
              if (eq > 0) {
                final key = entry.substring(0, eq).toUpperCase();
                final val = entry.substring(eq + 1).trim();
                if (key == 'TITLE') title = val;
                if (key == 'ARTIST') artist = val;
                if (key == 'ALBUM') album = val;
              }
            }
          }
        }
      }

      offset += length;
      if (isLast) break;
    }

    return ExtractedAudioMetadata(
      title: title,
      artist: artist,
      album: album,
      artworkBytes: artwork,
      qualityBadge: 'FLAC 24BIT',
    );
  }

  static ExtractedAudioMetadata _parseMp4(Uint8List bytes, String ext) {
    Uint8List? artwork;
    for (int i = 0; i < bytes.length - 12; i++) {
      if (bytes[i] == 0x63 && bytes[i + 1] == 0x6F && bytes[i + 2] == 0x76 && bytes[i + 3] == 0x72) {
        final searchEnd = (i + 512 * 1024).clamp(0, bytes.length);
        for (int j = i; j < searchEnd - 8; j++) {
          if ((bytes[j] == 0xFF && bytes[j + 1] == 0xD8 && bytes[j + 2] == 0xFF) ||
              (bytes[j] == 0x89 && bytes[j + 1] == 0x50 && bytes[j + 2] == 0x4E && bytes[j + 3] == 0x47)) {
            final atomSize = _readUint32BE(bytes, i - 4);
            final end = (i - 4 + atomSize).clamp(j + 1, bytes.length);
            artwork = bytes.sublist(j, end);
            break;
          }
        }
        if (artwork != null) break;
      }
    }
    return ExtractedAudioMetadata(
      artworkBytes: artwork,
      qualityBadge: ext == 'M4A' ? 'AAC 256K' : ext,
    );
  }

  static int _readSyncSafeInt(Uint8List b, int o) {
    return ((b[o] & 0x7F) << 21) |
        ((b[o + 1] & 0x7F) << 14) |
        ((b[o + 2] & 0x7F) << 7) |
        (b[o + 3] & 0x7F);
  }

  static int _readUint32BE(Uint8List b, int o) {
    return (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  }

  static int _readUint32LE(Uint8List b, int o) {
    return b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);
  }

  static String _decodeId3Text(Uint8List payload) {
    if (payload.isEmpty) return '';
    final encoding = payload[0];
    final data = payload.sublist(1);
    String raw;
    if (encoding == 1 || encoding == 2) {
      raw = _decodeUtf16(data, littleEndian: encoding == 1);
    } else if (encoding == 3) {
      raw = utf8.decode(data, allowMalformed: true);
    } else {
      raw = latin1.decode(data, allowInvalid: true);
    }
    return raw.replaceAll('\x00', '').trim();
  }

  static String _decodeUtf16(Uint8List data, {required bool littleEndian}) {
    if (data.length < 2) return '';
    int start = 0;
    bool le = littleEndian;
    if (data[0] == 0xFF && data[1] == 0xFE) {
      le = true;
      start = 2;
    } else if (data[0] == 0xFE && data[1] == 0xFF) {
      le = false;
      start = 2;
    }
    final units = <int>[];
    for (int i = start; i + 1 < data.length; i += 2) {
      final code = le ? (data[i] | (data[i + 1] << 8)) : ((data[i] << 8) | data[i + 1]);
      if (code == 0) break;
      units.add(code);
    }
    return String.fromCharCodes(units);
  }

  static Uint8List? _decodeApic(Uint8List payload) {
    if (payload.length < 4) return null;
    final encoding = payload[0];
    int i = 1;
    while (i < payload.length && payload[i] != 0) {
      i++;
    }
    i++;
    if (i >= payload.length) return null;
    i++;
    if (encoding == 1 || encoding == 2) {
      while (i + 1 < payload.length && !(payload[i] == 0 && payload[i + 1] == 0)) {
        i += 2;
      }
      i += 2;
    } else {
      while (i < payload.length && payload[i] != 0) {
        i++;
      }
      i++;
    }
    if (i >= payload.length) return null;
    return payload.sublist(i);
  }

  static Uint8List? _decodePicV2(Uint8List payload) {
    if (payload.length < 6) return null;
    final encoding = payload[0];
    int i = 5;
    if (encoding == 1 || encoding == 2) {
      while (i + 1 < payload.length && !(payload[i] == 0 && payload[i + 1] == 0)) {
        i += 2;
      }
      i += 2;
    } else {
      while (i < payload.length && payload[i] != 0) {
        i++;
      }
      i++;
    }
    if (i >= payload.length) return null;
    return payload.sublist(i);
  }
}
