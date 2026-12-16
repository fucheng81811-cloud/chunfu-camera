import 'package:flutter_test/flutter_test.dart';
import 'package:field_watermark_camera/models/cloud_settings.dart';
import 'package:field_watermark_camera/models/inspection_photo.dart';
import 'package:field_watermark_camera/models/location_info.dart';
import 'package:field_watermark_camera/models/watermark_config.dart';

void main() {
  group('WatermarkConfig', () {
    test('formats serial number with zero-padded counter and date', () {
      const cfg = WatermarkConfig(
        serialPrefix: 'INS',
        serialCounter: 7,
      );
      final dt = DateTime(2026, 12, 15, 9, 30, 0);
      expect(cfg.formattedSerial(dt), 'INS-20261215-007');
    });

    test('round-trips JSON serialization cleanly', () {
      const original = WatermarkConfig(
        projectName: '台北捷運環狀線工程',
        inspectionItem: 'B2 柱位鋼筋查驗',
        serialPrefix: 'MRT',
        serialCounter: 42,
        autoIncrementSerial: false,
        customNote: '保護層厚度符合規範',
        useManualLocation: true,
        manualLocation: '工區 A 棟地下二樓',
        showCoordinates: false,
        showCompanyLogo: false,
        showSerialNumber: false,
        position: WatermarkPosition.bottomRight,
        backgroundOpacity: 0.85,
        boardScale: 1.2,
        fontScale: 1.15,
      );

      final restored = WatermarkConfig.fromJson(original.toJson());
      expect(restored.projectName, original.projectName);
      expect(restored.inspectionItem, original.inspectionItem);
      expect(restored.serialPrefix, original.serialPrefix);
      expect(restored.serialCounter, original.serialCounter);
      expect(restored.autoIncrementSerial, original.autoIncrementSerial);
      expect(restored.customNote, original.customNote);
      expect(restored.useManualLocation, original.useManualLocation);
      expect(restored.manualLocation, original.manualLocation);
      expect(restored.showCoordinates, original.showCoordinates);
      expect(restored.showCompanyLogo, original.showCompanyLogo);
      expect(restored.showSerialNumber, original.showSerialNumber);
      expect(restored.position, original.position);
      expect(restored.backgroundOpacity, original.backgroundOpacity);
      expect(restored.boardScale, original.boardScale);
      expect(restored.fontScale, original.fontScale);
    });
  });

  group('CloudSettings.resolveFolderPath', () {
    test('expands dynamic placeholders and sanitizes unsafe characters', () {
      const settings = CloudSettings(
        folderTemplate: '/工程照片/{project}/{item}/{date}',
      );
      final path = settings.resolveFolderPath(
        projectName: '南港機房/擴建:一期',
        inspectionItem: '水電 管線',
        capturedAt: DateTime(2026, 12, 15, 14, 0),
      );
      expect(path, '/工程照片/南港機房_擴建_一期/水電_管線/2026-12-15');
    });

    test('prevents path traversal segments', () {
      const settings = CloudSettings(
        folderTemplate: '/../../{month}/{project}',
      );
      final path = settings.resolveFolderPath(
        projectName: '橋梁檢測',
        inspectionItem: '伸縮縫',
        capturedAt: DateTime(2026, 12, 15),
      );
      expect(path, '/2026-12/橋梁檢測');
    });
  });

  group('LocationInfo & InspectionPhoto', () {
    test('formats GPS coordinates with N/E hemispheres and accuracy', () {
      final loc = LocationInfo(
        latitude: 25.033964,
        longitude: 121.564468,
        accuracyMeters: 5.4,
        address: '台北市信義區市府路1號',
        fetchedAt: DateTime(2026, 12, 15),
      );
      expect(loc.formattedCoordinates, '25.033964°N, 121.564468°E (±5m)');
    });

    test('InspectionPhoto JSON round-trip preserves upload metadata', () {
      final photo = InspectionPhoto(
        id: 'p-1',
        localFilePath: '/tmp/CHK-20261215-001.jpg',
        fileName: 'CHK-20261215-001.jpg',
        capturedAt: DateTime(2026, 12, 15, 10, 0),
        projectName: '示範工程',
        inspectionItem: '防水施作',
        serialNumber: 'CHK-20261215-001',
        locationAddress: '台北市信義區',
        latitude: 25.033964,
        longitude: 121.564468,
        customNote: '已塗佈兩道',
        uploadStatus: UploadStatus.uploaded,
        remotePath: '/示範工程/2026-12-15/CHK-20261215-001.jpg',
      );
      final restored = InspectionPhoto.fromJson(photo.toJson());
      expect(restored.id, photo.id);
      expect(restored.uploadStatus, UploadStatus.uploaded);
      expect(restored.remotePath, photo.remotePath);
    });
  });
}
