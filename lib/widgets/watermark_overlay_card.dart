import 'package:flutter/material.dart';

import '../models/watermark_config.dart';
import '../theme/app_theme.dart';

/// Live HUD preview of the dark semi-transparent engineering nameplate shown
/// directly on top of the camera viewfinder. Matches [WatermarkRenderer].
class WatermarkOverlayCard extends StatelessWidget {
  final WatermarkSnapshot snapshot;
  final VoidCallback? onTap;

  const WatermarkOverlayCard({
    super.key,
    required this.snapshot,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgAlpha = (snapshot.backgroundOpacity * 255).round();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withAlpha(bgAlpha),
            borderRadius: BorderRadius.circular(12),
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
                  width: 5,
                  color: AppTheme.safetyAmber,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(14),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: const Color(0xFFEACCA6).withAlpha(90),
                                    width: 1,
                                  ),
                                ),
                                child: Image.asset(
                                  'assets/images/company_logo.png',
                                  height: 30,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                snapshot.projectName.trim().isEmpty
                                    ? '工程勘驗紀錄'
                                    : snapshot.projectName.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.safetyAmber.withAlpha(46),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppTheme.safetyAmber.withAlpha(166),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                snapshot.serialNumber,
                                style: const TextStyle(
                                  color: AppTheme.safetyAmberLight,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: Colors.white.withAlpha(42),
                        ),
                        const SizedBox(height: 7),
                        if (snapshot.inspectionItem.trim().isNotEmpty)
                          _MetaRow(
                            label: '巡檢項目',
                            value: snapshot.inspectionItem.trim(),
                          ),
                        _MetaRow(
                          label: '拍攝時間',
                          value: snapshot.formattedDateTime,
                        ),
                        _MetaRow(
                          label: '拍攝地點',
                          value: snapshot.locationAddress.trim().isEmpty
                              ? '未取得地點'
                              : snapshot.locationAddress.trim(),
                          maxLines: 2,
                        ),
                        if (snapshot.coordinatesText != null &&
                            snapshot.coordinatesText!.trim().isNotEmpty)
                          _MetaRow(
                            label: 'GPS 座標',
                            value: snapshot.coordinatesText!.trim(),
                          ),
                        if (snapshot.customNote.trim().isNotEmpty)
                          _MetaRow(
                            label: '備註說明',
                            value: snapshot.customNote.trim(),
                            maxLines: 3,
                          ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Icon(
                              Icons.edit_note_rounded,
                              size: 13,
                              color: AppTheme.safetyAmberLight.withAlpha(200),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '點擊編輯浮水印欄位',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppTheme.safetyAmberLight.withAlpha(200),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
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
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final int maxLines;

  const _MetaRow({
    required this.label,
    required this.value,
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
            width: 56,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 11,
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
              style: const TextStyle(
                color: Color(0xFFF8FAFC),
                fontSize: 11.5,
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
