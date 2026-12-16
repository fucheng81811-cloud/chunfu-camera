import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/cloud_settings.dart';
import '../models/inspection_photo.dart';
import '../models/location_info.dart';
import '../models/watermark_config.dart';
import '../services/cloud_upload_service.dart';
import '../services/location_service.dart';
import '../services/storage_service.dart';
import '../services/watermark_renderer.dart';

class AppController extends ChangeNotifier {
  final StorageService _storageService;
  final LocationService _locationService;
  final CloudUploadService _cloudUploadService;
  final Uuid _uuid = const Uuid();

  WatermarkConfig _watermarkConfig = const WatermarkConfig();
  CloudSettings _cloudSettings = const CloudSettings();
  String _cloudSecret = '';
  LocationInfo _locationInfo = LocationInfo.loading();
  List<InspectionPhoto> _photos = [];
  bool _isInitialized = false;
  bool _isBatchUploading = false;

  AppController({
    StorageService? storageService,
    LocationService? locationService,
    CloudUploadService? cloudUploadService,
  })  : _storageService = storageService ?? StorageService(),
        _locationService = locationService ?? LocationService(),
        _cloudUploadService = cloudUploadService ?? CloudUploadService();

  WatermarkConfig get watermarkConfig => _watermarkConfig;
  CloudSettings get cloudSettings => _cloudSettings;
  String get cloudSecret => _cloudSecret;
  LocationInfo get locationInfo => _locationInfo;
  List<InspectionPhoto> get photos => List.unmodifiable(_photos);
  bool get isInitialized => _isInitialized;
  bool get isBatchUploading => _isBatchUploading;

  int get pendingOrFailedCount => _photos
      .where((p) =>
          p.uploadStatus == UploadStatus.pending ||
          p.uploadStatus == UploadStatus.failed)
      .length;

  int get uploadedCount =>
      _photos.where((p) => p.uploadStatus == UploadStatus.uploaded).length;

  String get effectiveLocationText {
    if (_watermarkConfig.useManualLocation &&
        _watermarkConfig.manualLocation.trim().isNotEmpty) {
      return _watermarkConfig.manualLocation.trim();
    }
    return _locationInfo.address;
  }

  String? get effectiveCoordinatesText {
    if (!_watermarkConfig.showCoordinates || !_locationInfo.hasCoordinates) {
      return null;
    }
    return _locationInfo.formattedCoordinates;
  }

  Future<void> init() async {
    _watermarkConfig = await _storageService.loadWatermarkConfig();
    _cloudSettings = await _storageService.loadCloudSettings();
    _cloudSecret = await _storageService.loadCloudSecret();
    _photos = await _storageService.loadPhotos();
    _isInitialized = true;
    notifyListeners();

    // Fetch GPS in the background immediately so the camera starts without blocking.
    unawaited(refreshLocation());
  }

  Future<void> refreshLocation() async {
    _locationInfo = LocationInfo.loading();
    notifyListeners();

    _locationInfo = await _locationService.fetchCurrentLocation();
    notifyListeners();
  }

  Future<void> updateWatermarkConfig(WatermarkConfig config) async {
    _watermarkConfig = config;
    notifyListeners();
    await _storageService.saveWatermarkConfig(config);
  }

  Future<void> updateCloudSettings(
    CloudSettings settings, {
    required String secret,
  }) async {
    _cloudSettings = settings;
    _cloudSecret = secret;
    notifyListeners();
    await _storageService.saveCloudSettings(settings);
    await _storageService.saveCloudSecret(secret);
  }

  Future<CloudUploadResult> testCloudConnection({
    required CloudSettings settings,
    required String secret,
  }) {
    return _cloudUploadService.testConnection(
      settings: settings,
      secret: secret,
    );
  }

  /// Creates an immutable snapshot for the current instant, bakes the dark
  /// engineering nameplate onto the full-resolution image, saves it locally
  /// and to the device's gallery, and optionally kicks off background upload.
  Future<InspectionPhoto> processAndSaveCapturedPhoto(
    Uint8List rawImageBytes,
  ) async {
    final now = DateTime.now();
    final serialNumber = _watermarkConfig.formattedSerial(now);

    final snapshot = WatermarkSnapshot(
      projectName: _watermarkConfig.projectName,
      inspectionItem: _watermarkConfig.inspectionItem,
      serialNumber: serialNumber,
      capturedAt: now,
      locationAddress: effectiveLocationText,
      coordinatesText: effectiveCoordinatesText,
      customNote: _watermarkConfig.customNote,
      showCompanyLogo: _watermarkConfig.showCompanyLogo,
      showSerialNumber: _watermarkConfig.showSerialNumber,
      position: _watermarkConfig.position,
      backgroundOpacity: _watermarkConfig.backgroundOpacity,
      boardScale: _watermarkConfig.boardScale,
      fontScale: _watermarkConfig.fontScale,
    );

    final watermarkedJpeg = await WatermarkRenderer.renderWatermarkedJpeg(
      sourceImageBytes: rawImageBytes,
      snapshot: snapshot,
    );

    final timestampSlug = DateFormat('yyyyMMdd_HHmmss').format(now);
    final safeSerial = serialNumber.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final fileName = '${safeSerial}_$timestampSlug.jpg';

    final savedFile = await _storageService.saveWatermarkedPhoto(
      jpegBytes: watermarkedJpeg,
      fileName: fileName,
    );

    final photo = InspectionPhoto(
      id: _uuid.v4(),
      localFilePath: savedFile.path,
      fileName: fileName,
      capturedAt: now,
      projectName: snapshot.projectName,
      inspectionItem: snapshot.inspectionItem,
      serialNumber: snapshot.serialNumber,
      locationAddress: snapshot.locationAddress,
      latitude: _locationInfo.latitude,
      longitude: _locationInfo.longitude,
      customNote: snapshot.customNote,
      uploadStatus: UploadStatus.pending,
    );

    _photos = [photo, ..._photos];
    await _storageService.savePhotos(_photos);

    if (_watermarkConfig.autoIncrementSerial) {
      _watermarkConfig = _watermarkConfig.copyWith(
        serialCounter: _watermarkConfig.serialCounter + 1,
      );
      await _storageService.saveWatermarkConfig(_watermarkConfig);
    }

    notifyListeners();

    if (_cloudSettings.enabled &&
        _cloudSettings.isConfigured &&
        _cloudSettings.autoUploadAfterCapture) {
      unawaited(uploadPhotoById(photo.id));
    }

    return photo;
  }

  Future<CloudUploadResult> uploadPhotoById(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) {
      return const CloudUploadResult(success: false, message: '找不到該張照片');
    }

    final target = _photos[idx];
    if (target.uploadStatus == UploadStatus.uploading) {
      return const CloudUploadResult(success: false, message: '照片正在上傳中');
    }

    _updatePhotoRecord(
      target.copyWith(uploadStatus: UploadStatus.uploading, clearError: true),
    );

    final result = await _cloudUploadService.uploadPhoto(
      photo: target,
      settings: _cloudSettings,
      secret: _cloudSecret,
    );

    if (result.success) {
      _updatePhotoRecord(
        target.copyWith(
          uploadStatus: UploadStatus.uploaded,
          remotePath: result.remotePath,
          uploadedAt: DateTime.now(),
          clearError: true,
        ),
      );
    } else {
      _updatePhotoRecord(
        target.copyWith(
          uploadStatus: UploadStatus.failed,
          uploadError: result.message,
        ),
      );
    }

    await _storageService.savePhotos(_photos);
    return result;
  }

  Future<(int succeeded, int failed)> uploadAllPending() async {
    if (_isBatchUploading) return (0, 0);
    _isBatchUploading = true;
    notifyListeners();

    var succeeded = 0;
    var failed = 0;

    try {
      final queue = _photos
          .where((p) =>
              p.uploadStatus == UploadStatus.pending ||
              p.uploadStatus == UploadStatus.failed)
          .map((p) => p.id)
          .toList();

      for (final id in queue) {
        final res = await uploadPhotoById(id);
        if (res.success) {
          succeeded++;
        } else {
          failed++;
        }
      }
    } finally {
      _isBatchUploading = false;
      notifyListeners();
    }

    return (succeeded, failed);
  }

  Future<void> deletePhoto(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) return;
    final removed = _photos[idx];
    _photos = List.of(_photos)..removeAt(idx);
    notifyListeners();
    await _storageService.deletePhotoFile(removed.localFilePath);
    await _storageService.savePhotos(_photos);
  }

  void _updatePhotoRecord(InspectionPhoto updated) {
    final idx = _photos.indexWhere((p) => p.id == updated.id);
    if (idx == -1) return;
    final next = List.of(_photos);
    next[idx] = updated;
    _photos = next;
    notifyListeners();
  }
}
