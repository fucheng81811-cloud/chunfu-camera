import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cloud_settings.dart';
import '../models/inspection_photo.dart';
import '../models/watermark_config.dart';

class StorageService {
  static const _kWatermarkConfigKey = 'watermark_config_v1';
  static const _kCloudSettingsKey = 'cloud_settings_v1';
  static const _kPhotosIndexKey = 'inspection_photos_v1';
  static const _kCloudSecretKey = 'cloud_auth_secret_v1';

  final FlutterSecureStorage _secureStorage;

  StorageService({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  Future<WatermarkConfig> loadWatermarkConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kWatermarkConfigKey);
    if (raw == null || raw.isEmpty) return const WatermarkConfig();
    try {
      return WatermarkConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const WatermarkConfig();
    }
  }

  Future<void> saveWatermarkConfig(WatermarkConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWatermarkConfigKey, jsonEncode(config.toJson()));
  }

  Future<CloudSettings> loadCloudSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCloudSettingsKey);
    if (raw == null || raw.isEmpty) return const CloudSettings();
    try {
      return CloudSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const CloudSettings();
    }
  }

  Future<void> saveCloudSettings(CloudSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCloudSettingsKey, jsonEncode(settings.toJson()));
  }

  Future<String> loadCloudSecret() async {
    try {
      return (await _secureStorage.read(key: _kCloudSecretKey)) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> saveCloudSecret(String secret) async {
    if (secret.isEmpty) {
      await _secureStorage.delete(key: _kCloudSecretKey);
    } else {
      await _secureStorage.write(key: _kCloudSecretKey, value: secret);
    }
  }

  Future<Directory> _photosDir() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDocDir.path, 'inspection_photos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Writes watermarked JPEG bytes to private app storage and attempts to
  /// export a copy into the device's system photo gallery.
  Future<File> saveWatermarkedPhoto({
    required List<int> jpegBytes,
    required String fileName,
  }) async {
    final dir = await _photosDir();
    final filePath = p.join(dir.path, fileName);
    final file = File(filePath);
    await file.writeAsBytes(jpegBytes, flush: true);

    // Best-effort save to system gallery so the engineer can also access it via Photos.
    try {
      final hasPermission = await Gal.hasPermission(toAlbum: true);
      if (!hasPermission) {
        await Gal.requestPermission(toAlbum: true);
      }
      await Gal.putImage(file.path, album: '工程巡檢照片');
    } catch (_) {
      // Keep local file even if gallery permission was declined.
    }

    return file;
  }

  Future<List<InspectionPhoto>> loadPhotos() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPhotosIndexKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = decoded
          .map((e) => InspectionPhoto.fromJson(e as Map<String, dynamic>))
          .toList();
      items.sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<void> savePhotos(List<InspectionPhoto> photos) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(photos.map((e) => e.toJson()).toList());
    await prefs.setString(_kPhotosIndexKey, encoded);
  }

  Future<void> deletePhotoFile(String localFilePath) async {
    try {
      final file = File(localFilePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
