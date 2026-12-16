import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../models/watermark_config.dart';

/// Renders the dark semi-transparent engineering nameplate directly onto the
/// captured photograph using `dart:ui` (so CJK / Traditional Chinese characters
/// render sharply with native fonts) and encodes the final result as JPEG in a
/// background isolate.
class WatermarkRenderer {
  /// Caps longest edge to keep memory footprint low and NAS/4G uploads fast,
  /// while preserving crisp inspection detail.
  static const int maxLongestEdge = 2400;
  static const String companyLogoAssetPath = 'assets/images/company_logo.png';

  static Future<ui.Image?> _loadCompanyLogoImage() async {
    try {
      final data = await rootBundle.load(companyLogoAssetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> renderWatermarkedJpeg({
    required Uint8List sourceImageBytes,
    required WatermarkSnapshot snapshot,
    int jpegQuality = 88,
  }) async {
    final codec = await ui.instantiateImageCodec(sourceImageBytes);
    final frame = await codec.getNextFrame();
    final sourceImage = frame.image;
    final logoImage =
        snapshot.showCompanyLogo ? await _loadCompanyLogoImage() : null;

    final srcW = sourceImage.width.toDouble();
    final srcH = sourceImage.height.toDouble();

    final longest = math.max(srcW, srcH);
    final downscale = longest > maxLongestEdge ? maxLongestEdge / longest : 1.0;
    final outW = (srcW * downscale).round();
    final outH = (srcH * downscale).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
    );

    // 1. Draw the captured photo scaled to output dimensions.
    final paint = Paint()..filterQuality = FilterQuality.high;
    canvas.drawImageRect(
      sourceImage,
      Rect.fromLTWH(0, 0, srcW, srcH),
      Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
      paint,
    );

    // 2. Draw the high-contrast dark semi-transparent engineering nameplate.
    _drawEngineeringNameplate(
      canvas: canvas,
      canvasSize: Size(outW.toDouble(), outH.toDouble()),
      snapshot: snapshot,
      logoImage: logoImage,
    );

    final picture = recorder.endRecording();
    final compositeImage = await picture.toImage(outW, outH);
    final byteData = await compositeImage.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );

    sourceImage.dispose();
    logoImage?.dispose();
    compositeImage.dispose();
    picture.dispose();

    if (byteData == null) {
      throw StateError('無法擷取浮水印影像像素資料');
    }

    final rgbaBytes = byteData.buffer.asUint8List();
    final bytesOffset = rgbaBytes.offsetInBytes;

    // 3. Encode RGBA to JPEG inside an isolate so the UI remains smooth.
    return Isolate.run(() {
      final rawImg = img.Image.fromBytes(
        width: outW,
        height: outH,
        bytes: rgbaBytes.buffer,
        bytesOffset: bytesOffset,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      return Uint8List.fromList(img.encodeJpg(rawImg, quality: jpegQuality));
    });
  }

  static void _drawEngineeringNameplate({
    required Canvas canvas,
    required Size canvasSize,
    required WatermarkSnapshot snapshot,
    ui.Image? logoImage,
  }) {
    final shortSide = math.min(canvasSize.width, canvasSize.height);
    final unit = shortSide / 1000.0; // Base proportional scaling unit
    final boardScale = snapshot.boardScale.clamp(0.7, 1.3);
    final fontScale = snapshot.fontScale.clamp(0.75, 1.4);
    final bUnit = unit * boardScale;
    final fUnit = unit * fontScale;

    final margin = (28.0 * unit).clamp(16.0, 64.0);
    final availWidth = math.max(canvasSize.width - margin * 2, 240.0);
    final desiredCardWidth =
        math.max(shortSide * 0.86, 520.0 * unit) * boardScale;
    final cardWidth = desiredCardWidth.clamp(240.0, availWidth);

    final padH = (24.0 * bUnit).clamp(12.0, 52.0);
    final padV = (20.0 * bUnit).clamp(10.0, 44.0);
    final accentBarWidth = (10.0 * bUnit).clamp(5.0, 22.0);
    final cornerRadius = (16.0 * bUnit).clamp(8.0, 32.0);
    final contentWidth = math.max(cardWidth - padH * 2 - accentBarWidth, 160.0);

    final titleFontSize = (30.0 * fUnit).clamp(15.0, 72.0);
    final badgeFontSize = (21.0 * fUnit).clamp(11.0, 48.0);
    final labelFontSize = (22.0 * fUnit).clamp(11.0, 50.0);
    final valueFontSize = (23.0 * fUnit).clamp(12.0, 54.0);
    final rowGap = (10.0 * bUnit).clamp(5.0, 22.0);

    // Prepare optional badge painter (Serial Number)
    final showBadge =
        snapshot.showSerialNumber && snapshot.serialNumber.trim().isNotEmpty;
    final badgePadH = (12.0 * bUnit).clamp(6.0, 26.0);
    final badgePadV = (5.0 * bUnit).clamp(3.0, 12.0);
    TextPainter? badgePainter;
    var badgeTotalW = 0.0;
    var badgeTotalH = 0.0;
    if (showBadge) {
      badgePainter = TextPainter(
        text: TextSpan(
          text: snapshot.serialNumber,
          style: TextStyle(
            color: const Color(0xFFFCD34D),
            fontSize: badgeFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: contentWidth * 0.52);
      badgeTotalW = badgePainter.width + badgePadH * 2;
      badgeTotalH = badgePainter.height + badgePadV * 2;
    }

    // Optional company logo box on the left of header
    final hasLogo = logoImage != null;
    final logoPadH = (9.0 * bUnit).clamp(4.0, 20.0);
    final logoPadV = (7.0 * bUnit).clamp(3.0, 16.0);
    final logoGap = (14.0 * bUnit).clamp(6.0, 28.0);
    final logoImgH = (56.0 * bUnit).clamp(24.0, 120.0);
    final logoAspect =
        hasLogo ? logoImage.width / math.max(logoImage.height, 1) : 1.0;
    final logoImgW = logoImgH * logoAspect;
    final logoBoxW = hasLogo ? logoImgW + logoPadH * 2 : 0.0;
    final logoBoxH = hasLogo ? logoImgH + logoPadV * 2 : 0.0;
    final logoOccupiedW = hasLogo ? logoBoxW + logoGap : 0.0;

    // Prepare title painter (Project Name)
    final badgeOccupiedW = showBadge ? badgeTotalW + (14.0 * bUnit) : 0.0;
    final titleMaxWidth = math.max(
      contentWidth - logoOccupiedW - badgeOccupiedW,
      contentWidth * 0.30,
    );
    final titlePainter = TextPainter(
      text: TextSpan(
        text: snapshot.projectName.trim().isEmpty
            ? '工程勘驗紀錄'
            : snapshot.projectName.trim(),
        style: TextStyle(
          color: Colors.white,
          fontSize: titleFontSize,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: titleMaxWidth);

    final headerHeight =
        math.max(math.max(titlePainter.height, badgeTotalH), logoBoxH);

    // Build rows
    final rows = <(String, String)>[
      if (snapshot.inspectionItem.trim().isNotEmpty)
        ('巡檢項目', snapshot.inspectionItem.trim()),
      ('拍攝時間', snapshot.formattedDateTime),
      ('拍攝地點', snapshot.locationAddress.trim().isEmpty
          ? '未取得地點'
          : snapshot.locationAddress.trim()),
      if (snapshot.coordinatesText != null &&
          snapshot.coordinatesText!.trim().isNotEmpty)
        ('GPS 座標', snapshot.coordinatesText!.trim()),
      if (snapshot.customNote.trim().isNotEmpty)
        ('備註說明', snapshot.customNote.trim()),
    ];

    final labelColWidth =
        (labelFontSize * 4.7).clamp(64.0, contentWidth * 0.36);
    final valueColWidth =
        math.max(contentWidth - labelColWidth - (12.0 * bUnit), 90.0);

    final preparedRows = <(TextPainter, TextPainter, double)>[];
    double rowsTotalHeight = 0;

    for (final (label, value) in rows) {
      final labelPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: const Color(0xFF94A3B8),
            fontSize: labelFontSize,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: labelColWidth);

      final valuePainter = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            color: const Color(0xFFF8FAFC),
            fontSize: valueFontSize,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: label == '備註說明' ? 4 : 2,
        ellipsis: '…',
      )..layout(maxWidth: valueColWidth);

      final rowH = math.max(labelPainter.height, valuePainter.height);
      preparedRows.add((labelPainter, valuePainter, rowH));
      rowsTotalHeight += rowH + rowGap;
    }
    if (preparedRows.isNotEmpty) {
      rowsTotalHeight -= rowGap;
    }

    final dividerSpace = (18.0 * bUnit).clamp(10.0, 36.0);
    final cardHeight = padV + headerHeight + dividerSpace + rowsTotalHeight + padV;

    // Position the card according to user preference (clamped inside canvas)
    late final double left;
    late final double top;
    switch (snapshot.position) {
      case WatermarkPosition.bottomLeft:
        left = margin;
        top = math.max(margin, canvasSize.height - margin - cardHeight);
      case WatermarkPosition.bottomRight:
        left = math.max(margin, canvasSize.width - margin - cardWidth);
        top = math.max(margin, canvasSize.height - margin - cardHeight);
      case WatermarkPosition.topLeft:
        left = margin;
        top = margin;
      case WatermarkPosition.topRight:
        left = math.max(margin, canvasSize.width - margin - cardWidth);
        top = margin;
    }

    final cardRect = Rect.fromLTWH(left, top, cardWidth, cardHeight);
    final cardRRect = RRect.fromRectAndRadius(
      cardRect,
      Radius.circular(cornerRadius),
    );

    // Subtle drop shadow for legibility on bright concrete/sky backgrounds
    canvas.save();
    canvas.drawRRect(
      cardRRect.shift(Offset(0, 4 * unit)),
      Paint()
        ..color = Colors.black.withAlpha(90)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * unit),
    );

    // Translucent dark obsidian fill
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = const Color(0xFF0F172A)
            .withAlpha((snapshot.backgroundOpacity * 255).round()),
    );

    // Clip inside rounded card to draw crisp left safety-amber accent bar
    canvas.clipRRect(cardRRect);
    canvas.drawRect(
      Rect.fromLTWH(left, top, accentBarWidth, cardHeight),
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.restore();

    // Subtle border stroke
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = Colors.white.withAlpha(56)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.6 * unit).clamp(1.0, 3.0),
    );

    final contentLeft = left + accentBarWidth + padH;
    var cursorY = top + padV;

    // Paint optional company logo badge on header left
    if (hasLogo) {
      final logoTop = cursorY + (headerHeight - logoBoxH) / 2;
      final logoRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(contentLeft, logoTop, logoBoxW, logoBoxH),
        Radius.circular(10.0 * unit),
      );
      canvas.drawRRect(
        logoRRect,
        Paint()..color = Colors.white.withAlpha(14),
      );
      canvas.drawRRect(
        logoRRect,
        Paint()
          ..color = const Color(0xFFEACCA6).withAlpha(90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.4 * unit).clamp(1.0, 2.5),
      );
      canvas.drawImageRect(
        logoImage,
        Rect.fromLTWH(
          0,
          0,
          logoImage.width.toDouble(),
          logoImage.height.toDouble(),
        ),
        Rect.fromLTWH(
          contentLeft + logoPadH,
          logoTop + logoPadV,
          logoImgW,
          logoImgH,
        ),
        Paint()..filterQuality = FilterQuality.high,
      );
    }

    // Paint project title
    titlePainter.paint(
      canvas,
      Offset(
        contentLeft + logoOccupiedW,
        cursorY + (headerHeight - titlePainter.height) / 2,
      ),
    );

    // Paint optional serial number pill badge on top right
    if (showBadge && badgePainter != null) {
      final badgeLeft = left + cardWidth - padH - badgeTotalW;
      final badgeTop = cursorY + (headerHeight - badgeTotalH) / 2;
      final badgeRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(badgeLeft, badgeTop, badgeTotalW, badgeTotalH),
        Radius.circular(8.0 * unit),
      );
      canvas.drawRRect(
        badgeRRect,
        Paint()..color = const Color(0xFFF59E0B).withAlpha(46),
      );
      canvas.drawRRect(
        badgeRRect,
        Paint()
          ..color = const Color(0xFFF59E0B).withAlpha(166)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.4 * unit).clamp(1.0, 2.5),
      );
      badgePainter.paint(
        canvas,
        Offset(badgeLeft + badgePadH, badgeTop + badgePadV),
      );
    }

    cursorY += headerHeight + dividerSpace / 2;

    // Divider line
    canvas.drawLine(
      Offset(contentLeft, cursorY),
      Offset(left + cardWidth - padH, cursorY),
      Paint()
        ..color = Colors.white.withAlpha(42)
        ..strokeWidth = (1.4 * unit).clamp(1.0, 2.5),
    );

    cursorY += dividerSpace / 2;

    // Paint structured metadata rows
    for (final (labelPainter, valuePainter, rowH) in preparedRows) {
      labelPainter.paint(canvas, Offset(contentLeft, cursorY));
      valuePainter.paint(
        canvas,
        Offset(contentLeft + labelColWidth + (12.0 * bUnit), cursorY),
      );
      cursorY += rowH + rowGap;
    }
  }
}
