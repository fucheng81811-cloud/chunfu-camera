import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:field_watermark_camera/models/watermark_config.dart';
import 'package:field_watermark_camera/services/watermark_renderer.dart';
import 'package:field_watermark_camera/widgets/watermark_overlay_card.dart';

void main() {
  testWidgets(
      'WatermarkOverlayCard renders company logo, all engineering fields, and handles tap',
      (tester) async {
    var tapped = false;
    final snapshot = WatermarkSnapshot(
      projectName: '南港機房擴建工程',
      inspectionItem: 'B2 柱位鋼筋查驗',
      serialNumber: 'CHK-20261215-001',
      capturedAt: DateTime(2026, 12, 15, 10, 30, 45),
      locationAddress: '台北市南港區經貿二路1號',
      coordinatesText: '25.056789°N, 121.617890°E (±4m)',
      customNote: '箍筋間距 15cm 符合規範',
      showCompanyLogo: true,
      position: WatermarkPosition.bottomLeft,
      backgroundOpacity: 0.78,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatermarkOverlayCard(
            snapshot: snapshot,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('南港機房擴建工程'), findsOneWidget);
    expect(find.text('CHK-20261215-001'), findsOneWidget);
    expect(find.text('B2 柱位鋼筋查驗'), findsOneWidget);
    expect(find.text('台北市南港區經貿二路1號'), findsOneWidget);
    expect(find.text('箍筋間距 15cm 符合規範'), findsOneWidget);

    await tester.tap(find.byType(WatermarkOverlayCard));
    expect(tapped, isTrue);
  });

  testWidgets('WatermarkOverlayCard hides company logo and serial number when disabled',
      (tester) async {
    final snapshot = WatermarkSnapshot(
      projectName: '示範工程',
      inspectionItem: '防水檢查',
      serialNumber: 'CHK-20261215-002',
      capturedAt: DateTime(2026, 12, 15, 10, 30, 45),
      locationAddress: '台北市信義區',
      customNote: '',
      showCompanyLogo: false,
      showSerialNumber: false,
      position: WatermarkPosition.bottomLeft,
      backgroundOpacity: 0.78,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatermarkOverlayCard(snapshot: snapshot),
        ),
      ),
    );

    expect(find.byType(Image), findsNothing);
    expect(find.text('CHK-20261215-002'), findsNothing);
    expect(find.text('示範工程'), findsOneWidget);
  });

  testWidgets(
      'WatermarkRenderer bakes nameplate with company logo and outputs valid JPEG bytes',
      (tester) async {
    // Generate a 1200x900 synthetic test photo in memory
    final raw = img.Image(width: 1200, height: 900);
    img.fill(raw, color: img.ColorRgb8(110, 130, 150));
    final sourceBytes = Uint8List.fromList(img.encodeJpg(raw, quality: 90));

    final snapshot = WatermarkSnapshot(
      projectName: '測試工程專案',
      inspectionItem: '防水施作檢查',
      serialNumber: 'CHK-20261215-002',
      capturedAt: DateTime(2026, 12, 15, 11, 0, 0),
      locationAddress: '台北市信義區市府路1號',
      coordinatesText: '25.033964°N, 121.564468°E',
      customNote: '第一道底漆塗佈完成',
      showCompanyLogo: true,
      position: WatermarkPosition.bottomLeft,
      backgroundOpacity: 0.80,
    );

    final outputJpeg = await tester.runAsync(() {
      return WatermarkRenderer.renderWatermarkedJpeg(
        sourceImageBytes: sourceBytes,
        snapshot: snapshot,
      );
    });

    expect(outputJpeg, isNotNull);
    expect(outputJpeg!.length, greaterThan(2000));
    // Verify JPEG SOI header (0xFF 0xD8)
    expect(outputJpeg[0], 0xFF);
    expect(outputJpeg[1], 0xD8);

    // Verify decoded dimensions match source image
    final decoded = img.decodeJpg(outputJpeg);
    expect(decoded, isNotNull);
    expect(decoded!.width, 1200);
    expect(decoded.height, 900);

    // Also verify enlarged boardScale (1.30) and fontScale (1.40) render safely
    final largeSnapshot = WatermarkSnapshot(
      projectName: '大型看板與放大字體測試專案',
      inspectionItem: '結構柱位鋼筋查驗',
      serialNumber: 'CHK-20261216-003',
      capturedAt: DateTime(2026, 12, 16, 9, 35, 0),
      locationAddress: '台北市信義區市府路1號',
      coordinatesText: '25.033964°N, 121.564468°E',
      customNote: '測試最大倍率排版不超出邊界',
      showCompanyLogo: true,
      showSerialNumber: false,
      position: WatermarkPosition.bottomRight,
      backgroundOpacity: 0.85,
      boardScale: 1.3,
      fontScale: 1.4,
    );
    final largeJpeg = await tester.runAsync(() {
      return WatermarkRenderer.renderWatermarkedJpeg(
        sourceImageBytes: sourceBytes,
        snapshot: largeSnapshot,
      );
    });
    expect(largeJpeg, isNotNull);
    expect(largeJpeg![0], 0xFF);
    expect(largeJpeg[1], 0xD8);
  });
}
