import 'package:flutter/material.dart';

import '../models/watermark_config.dart';
import '../theme/app_theme.dart';

/// Live HUD preview of the dark semi-transparent engineering nameplate shown
/// directly on top of the camera viewfinder. Matches [WatermarkRenderer].
class WatermarkOverlayCard extends StatelessWidget {
  final WatermarkSnapshot snapshot;
  final VoidCallback? onTap;
  final bool showEditHint;

  const WatermarkOverlayCard({
    super.key,
    required this.snapshot,
    this.onTap,
    this.showEditHint = true,
  });

  @override
  Widget build(BuildContext context) {
    final bgAlpha = (snapshot.backgroundOpacity * 255).round();
    final bScale = snapshot.boardScale.clamp(0.7, 1.3);
    final fScale = snapshot.fontScale.clamp(0.75, 1.4);

    final padH = (12.0 * bScale).clamp(8.0, 18.0);
    final padV = (10.0 * bScale).clamp(6.0, 16.0);
    final radius = (12.0 * bScale).clamp(8.0, 16.0);
    final accentWidth = (5.0 * bScale).clamp(3.5, 7.5);
    final logoHeight = (30.0 * bScale).clamp(20.0, 44.0);

    final titleSize = (14.5 * fScale).clamp(11.0, 22.0);
    final badgeSize = (10.5 * fScale).clamp(8.5, 16.0);
    final labelSize = (11.0 * fScale).clamp(8.5, 16.0);
    final valueSize = (11.5 * fScale).clamp(9.0, 17.0);
    final labelWidth = (56.0 * fScale).clamp(44.0, 88.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final desiredMaxW = 320.0 * bScale;
        final maxW = constraints.hasBoundedWidth
            ? desiredMaxW.clamp(210.0, constraints.maxWidth)
            : desiredMaxW;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Container(
              constraints: BoxConstraints(maxWidth: maxW),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withAlpha(bgAlpha),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: Colors.white.withAlpha(56),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(90),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Safety amber accent bar on left
                    Container(
                      width: accentWidth,
                      color: AppTheme.safetyAmber,
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(padH, padV, padH, padV),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header: Company Logo + Project Name + Serial Badge
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (snapshot.showCompanyLogo) ...[
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: (5.0 * bScale).clamp(3.0, 8.0),
                                      vertical: (4.0 * bScale).clamp(2.5, 6.0),
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(14),
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: const Color(0xFFEACCA6)
                                            .withAlpha(90),
                                        width: 1,
                                      ),
                                    ),
                                    child: Image.asset(
                                      'assets/images/company_logo.png',
                                      height: logoHeight,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  SizedBox(width: (8.0 * bScale).clamp(5.0, 12.0)),
                                ],
                                Expanded(
                                  child: Text(
                                    snapshot.projectName.trim().isEmpty
                                        ? '工程勘驗紀錄'
                                        : snapshot.projectName.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: titleSize,
                                      fontWeight: FontWeight.w800,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                                if (snapshot.showSerialNumber &&
                                    snapshot.serialNumber.trim().isNotEmpty) ...[
                                  SizedBox(
                                      width: (8.0 * bScale).clamp(5.0, 12.0)),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          (7.0 * bScale).clamp(5.0, 10.0),
                                      vertical: (3.0 * bScale).clamp(2.0, 5.0),
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.safetyAmber.withAlpha(46),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color:
                                            AppTheme.safetyAmber.withAlpha(166),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      snapshot.serialNumber,
                                      style: TextStyle(
                                        color: AppTheme.safetyAmberLight,
                                        fontSize: badgeSize,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: (7.0 * bScale).clamp(4.0, 11.0)),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: Colors.white.withAlpha(42),
                            ),
                            SizedBox(height: (7.0 * bScale).clamp(4.0, 11.0)),
                            if (snapshot.inspectionItem.trim().isNotEmpty)
                              _MetaRow(
                                label: '巡檢項目',
                                value: snapshot.inspectionItem.trim(),
                                labelSize: labelSize,
                                valueSize: valueSize,
                                labelWidth: labelWidth,
                              ),
                            _MetaRow(
                              label: '拍攝時間',
                              value: snapshot.formattedDateTime,
                              labelSize: labelSize,
                              valueSize: valueSize,
                              labelWidth: labelWidth,
                            ),
                            _MetaRow(
                              label: '拍攝地點',
                              value: snapshot.locationAddress.trim().isEmpty
                                  ? '未取得地點'
                                  : snapshot.locationAddress.trim(),
                              maxLines: 2,
                              labelSize: labelSize,
                              valueSize: valueSize,
                              labelWidth: labelWidth,
                            ),
                            if (snapshot.coordinatesText != null &&
                                snapshot.coordinatesText!.trim().isNotEmpty)
                              _MetaRow(
                                label: 'GPS 座標',
                                value: snapshot.coordinatesText!.trim(),
                                labelSize: labelSize,
                                valueSize: valueSize,
                                labelWidth: labelWidth,
                              ),
                            if (snapshot.customNote.trim().isNotEmpty)
                              _MetaRow(
                                label: '備註說明',
                                value: snapshot.customNote.trim(),
                                maxLines: 3,
                                labelSize: labelSize,
                                valueSize: valueSize,
                                labelWidth: labelWidth,
                              ),
                            if (showEditHint) ...[
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.edit_note_rounded,
                                    size: 13,
                                    color: AppTheme.safetyAmberLight
                                        .withAlpha(200),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '點擊編輯浮水印欄位',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.safetyAmberLight
                                          .withAlpha(200),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final int maxLines;
  final double labelSize;
  final double valueSize;
  final double labelWidth;

  const _MetaRow({
    required this.label,
    required this.value,
    required this.labelSize,
    required this.valueSize,
    required this.labelWidth,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: TextStyle(
                color: const Color(0xFF94A3B8),
                fontSize: labelSize,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: const Color(0xFFF8FAFC),
                fontSize: valueSize,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
