import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class IntakeImageType {
  const IntakeImageType({required this.mimeType, required this.extension});

  final String mimeType;
  final String extension;
}

IntakeImageType detectIntakeImageType(Uint8List bytes, [String name = '']) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return const IntakeImageType(mimeType: 'image/jpeg', extension: 'jpg');
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return const IntakeImageType(mimeType: 'image/png', extension: 'png');
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46) {
    return const IntakeImageType(mimeType: 'image/gif', extension: 'gif');
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return const IntakeImageType(mimeType: 'image/webp', extension: 'webp');
  }
  if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
    return const IntakeImageType(mimeType: 'image/bmp', extension: 'bmp');
  }
  if (bytes.length >= 4 &&
      ((bytes[0] == 0x49 &&
              bytes[1] == 0x49 &&
              bytes[2] == 0x2A &&
              bytes[3] == 0x00) ||
          (bytes[0] == 0x4D &&
              bytes[1] == 0x4D &&
              bytes[2] == 0x00 &&
              bytes[3] == 0x2A))) {
    return const IntakeImageType(mimeType: 'image/tiff', extension: 'tiff');
  }
  if (bytes.length >= 12 &&
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12)).toLowerCase();
    if (brand.startsWith('hei') ||
        brand == 'mif1' ||
        brand == 'msf1' ||
        brand == 'hevc') {
      return const IntakeImageType(mimeType: 'image/heic', extension: 'heic');
    }
    if (brand.startsWith('avi')) {
      return const IntakeImageType(mimeType: 'image/avif', extension: 'avif');
    }
  }

  final lower = name.trim().toLowerCase();
  const byExt = <String, IntakeImageType>{
    '.jpg': IntakeImageType(mimeType: 'image/jpeg', extension: 'jpg'),
    '.jpeg': IntakeImageType(mimeType: 'image/jpeg', extension: 'jpg'),
    '.png': IntakeImageType(mimeType: 'image/png', extension: 'png'),
    '.gif': IntakeImageType(mimeType: 'image/gif', extension: 'gif'),
    '.webp': IntakeImageType(mimeType: 'image/webp', extension: 'webp'),
    '.bmp': IntakeImageType(mimeType: 'image/bmp', extension: 'bmp'),
    '.tif': IntakeImageType(mimeType: 'image/tiff', extension: 'tiff'),
    '.tiff': IntakeImageType(mimeType: 'image/tiff', extension: 'tiff'),
    '.heic': IntakeImageType(mimeType: 'image/heic', extension: 'heic'),
    '.heif': IntakeImageType(mimeType: 'image/heif', extension: 'heif'),
    '.avif': IntakeImageType(mimeType: 'image/avif', extension: 'avif'),
  };
  for (final entry in byExt.entries) {
    if (lower.endsWith(entry.key)) return entry.value;
  }
  return const IntakeImageType(
    mimeType: 'application/octet-stream',
    extension: 'img',
  );
}

String intakePhotoFileName(String name, Uint8List bytes) {
  final type = detectIntakeImageType(bytes, name);
  final trimmed = name.trim();
  final base = trimmed.isEmpty
      ? 'photo'
      : trimmed.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
  final safeBase = base.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_');
  return '${safeBase.isEmpty ? 'photo' : safeBase}.${type.extension}';
}

class IntakePickedPhoto {
  IntakePickedPhoto({
    required this.bytes,
    required this.name,
    this.path = '',
    String? mimeType,
  }) : mimeType = mimeType ?? detectIntakeImageType(bytes, name).mimeType;

  final Uint8List bytes;
  final String name;
  final String path;
  final String mimeType;

  Map<String, String> toJson() => {
        'path': path,
        'name': name,
        'mimeType': mimeType,
      };

  static Future<IntakePickedPhoto?> fromXFile(XFile file) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    final name = intakePhotoFileName(file.name, bytes);
    var path = file.path;
    try {
      final dest = File(
        '${Directory.systemTemp.path}/nexera_intake_${DateTime.now().microsecondsSinceEpoch}_$name',
      );
      await dest.writeAsBytes(bytes, flush: true);
      path = dest.path;
    } catch (_) {}
    return IntakePickedPhoto(
      bytes: bytes,
      name: name,
      path: path,
      mimeType: detectIntakeImageType(bytes, name).mimeType,
    );
  }

  static Future<IntakePickedPhoto?> fromPath(String path, String name) async {
    if (path.trim().isEmpty) return null;
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final resolved = intakePhotoFileName(name, bytes);
      return IntakePickedPhoto(
        bytes: bytes,
        name: resolved,
        path: path,
        mimeType: detectIntakeImageType(bytes, resolved).mimeType,
      );
    } catch (_) {
      return null;
    }
  }
}

class IntakePhotoSession {
  static const _key = 'nexera.intake.photo.session';
  static List<XFile> lostFiles = const [];
  static var _lostLoaded = false;

  static Future<void> save(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(data));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }

  static Future<List<XFile>> takeLostFiles() async {
    if (_lostLoaded) {
      final files = lostFiles;
      lostFiles = const [];
      return files;
    }
    _lostLoaded = true;
    try {
      final response = await ImagePicker().retrieveLostData();
      if (response.isEmpty) {
        lostFiles = const [];
        return lostFiles;
      }
      if (response.files != null && response.files!.isNotEmpty) {
        lostFiles = List<XFile>.from(response.files!);
      } else if (response.file != null) {
        lostFiles = [response.file!];
      }
    } catch (_) {
      lostFiles = const [];
    }
    final files = lostFiles;
    lostFiles = const [];
    return files;
  }

  static Future<List<IntakePickedPhoto>> photosFromSession(
    Map<String, dynamic>? session,
  ) async {
    final photos = <IntakePickedPhoto>[];
    final rows = session?['photos'];
    if (rows is List) {
      for (final row in rows) {
        if (row is! Map) continue;
        final photo = await IntakePickedPhoto.fromPath(
          '${row['path'] ?? ''}',
          '${row['name'] ?? 'photo.jpg'}',
        );
        if (photo != null) photos.add(photo);
      }
    }
    for (final file in await takeLostFiles()) {
      if (photos.length >= 5) break;
      final photo = await IntakePickedPhoto.fromXFile(file);
      if (photo == null) continue;
      final already = photos.any(
        (item) => item.path.isNotEmpty && item.path == photo.path,
      );
      if (!already) photos.add(photo);
    }
    return photos;
  }
}

Future<List<XFile>> pickIntakeImages({
  required bool camera,
  required int remaining,
}) async {
  final picker = ImagePicker();
  if (camera) {
    final file = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1920,
      preferredCameraDevice: CameraDevice.rear,
      requestFullMetadata: false,
    );
    if (file != null) return <XFile>[file];
    return IntakePhotoSession.takeLostFiles();
  }
  final picked = await picker.pickMultiImage(
    limit: remaining < 1 ? 1 : remaining,
    requestFullMetadata: false,
  );
  if (picked.isNotEmpty) return picked;
  return IntakePhotoSession.takeLostFiles();
}
