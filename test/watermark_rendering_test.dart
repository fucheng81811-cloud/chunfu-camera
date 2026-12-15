import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:field_watermark_camera/models/watermark_config.dart';
import 'package:field_watermark_camera/services/watermark_renderer.dart';
import 'package:field_watermark_camera/widgets/watermark_overlay_card.dart';

void main() {
  testWidgets('WatermarkOverlayCard renders all engineering fields and handles tap',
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

    expect(find.text('南港機房擴建工程'), findsOneWidget);
    expect(find.text('CHK-20261215-001'), findsOneWidget);
    expect(find.text('B2 柱位鋼筋查驗'), findsOneWidget);
    expect(find.text('台北市南港區經貿二路1號'), findsOneWidget);
    expect(find.text('箍筋間距 15cm 符合規範'), findsOneWidget);

    await tester.tap(find.byType(WatermarkOverlayCard));
    expect(tapped, isTrue);
  });

  testWidgets('WatermarkRenderer bakes nameplate and outputs valid JPEG bytes',
      (tester) async {
    // Generate a 640x480 synthetic test photo in memory
    final raw = img.Image(width: 640, height: 480);
    img.fill(raw, color: img.ColorRgb8(120, 140, 160));
    final sourceBytes = Uint8List.fromList(img.encodeJpg(raw, quality: 90));

    final snapshot = WatermarkSnapshot(
      projectName: '測試工程專案',
      inspectionItem: '防水施作檢查',
      serialNumber: 'CHK-20261215-002',
      capturedAt: DateTime(2026, 12, 15, 11, 0, 0),
      locationAddress: '台北市信義區市府路1號',
      coordinatesText: '25.033964°N, 121.564468°E',
      customNote: '第一道底漆塗佈完成',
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
    expect(outputJpeg!.length, greaterThan(1000));
    // Verify JPEG SOI header (0xFF 0xD8)
    expect(outputJpeg[0], 0xFF);
    expect(outputJpeg[1], 0xD8);

    // Verify decoded dimensions match source image
    final decoded = img.decodeJpg(outputJpeg);
    expect(decoded, isNotNull);
    expect(decoded!.width, 640);
    expect(decoded.height, 480);
  });
}
