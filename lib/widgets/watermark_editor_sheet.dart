import 'package:flutter/material.dart';

import '../models/watermark_config.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'watermark_overlay_card.dart';

/// Bottom sheet for editing engineering watermark fields (project, inspection
/// item, serial number, custom remarks, location override, and nameplate layout).
class WatermarkEditorSheet extends StatefulWidget {
  final AppController controller;

  const WatermarkEditorSheet({
    super.key,
    required this.controller,
  });

  static Future<void> show(BuildContext context, AppController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => WatermarkEditorSheet(controller: controller),
    );
  }

  @override
  State<WatermarkEditorSheet> createState() => _WatermarkEditorSheetState();
}

class _WatermarkEditorSheetState extends State<WatermarkEditorSheet> {
  static const _quickItems = [
    '現場結構勘驗',
    '鋼筋綁紮查驗',
    '模板支撐檢查',
    '水電管線巡檢',
    '防水工程施作',
    '工地安全衛生',
    '缺失複檢紀錄',
  ];

  static const _quickNotes = [
    '施工符合圖說規範',
    '發現異常，需立即改善',
    '施工前現況紀錄',
    '施工中品質查驗',
    '改善完成複檢合格',
  ];

  late final TextEditingController _projectCtrl;
  late final TextEditingController _itemCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _counterCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _manualLocCtrl;

  late bool _autoIncrement;
  late bool _useManualLocation;
  late bool _showCoordinates;
  late bool _showCompanyLogo;
  late bool _showSerialNumber;
  late WatermarkPosition _position;
  late double _opacity;
  late double _boardScale;
  late double _fontScale;

  @override
  void initState() {
    super.initState();
    final cfg = widget.controller.watermarkConfig;
    _projectCtrl = TextEditingController(text: cfg.projectName);
    _itemCtrl = TextEditingController(text: cfg.inspectionItem);
    _prefixCtrl = TextEditingController(text: cfg.serialPrefix);
    _counterCtrl = TextEditingController(text: cfg.serialCounter.toString());
    _noteCtrl = TextEditingController(text: cfg.customNote);
    _manualLocCtrl = TextEditingController(text: cfg.manualLocation);
    _autoIncrement = cfg.autoIncrementSerial;
    _useManualLocation = cfg.useManualLocation;
    _showCoordinates = cfg.showCoordinates;
    _showCompanyLogo = cfg.showCompanyLogo;
    _showSerialNumber = cfg.showSerialNumber;
    _position = cfg.position;
    _opacity = cfg.backgroundOpacity;
    _boardScale = cfg.boardScale;
    _fontScale = cfg.fontScale;
  }

  @override
  void dispose() {
    _projectCtrl.dispose();
    _itemCtrl.dispose();
    _prefixCtrl.dispose();
    _counterCtrl.dispose();
    _noteCtrl.dispose();
    _manualLocCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final parsedCounter = int.tryParse(_counterCtrl.text.trim()) ?? 1;
    final updated = WatermarkConfig(
      projectName: _projectCtrl.text.trim(),
      inspectionItem: _itemCtrl.text.trim(),
      serialPrefix: _prefixCtrl.text.trim().isEmpty
          ? 'CHK'
          : _prefixCtrl.text.trim().toUpperCase(),
      serialCounter: parsedCounter < 1 ? 1 : parsedCounter,
      autoIncrementSerial: _autoIncrement,
      customNote: _noteCtrl.text.trim(),
      useManualLocation: _useManualLocation,
      manualLocation: _manualLocCtrl.text.trim(),
      showCoordinates: _showCoordinates,
      showCompanyLogo: _showCompanyLogo,
      showSerialNumber: _showSerialNumber,
      position: _position,
      backgroundOpacity: _opacity,
      boardScale: _boardScale,
      fontScale: _fontScale,
    );
    await widget.controller.updateWatermarkConfig(updated);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderDark,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.engineering_rounded,
                        color: AppTheme.safetyAmber,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          '工程浮水印欄位設定',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton(
                        onPressed: _save,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                        ),
                        child: const Text('套用'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderDark),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    children: [
                      const _SectionTitle('工程與巡檢資訊'),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _projectCtrl,
                        decoration: const InputDecoration(
                          labelText: '工程名稱 / 案場名稱',
                          hintText: '例如：台北南港機房擴建工程',
                          prefixIcon: Icon(Icons.apartment_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _itemCtrl,
                        decoration: const InputDecoration(
                          labelText: '巡檢項目',
                          hintText: '例如：B2 柱位鋼筋查驗',
                          prefixIcon: Icon(Icons.fact_check_rounded),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _quickItems.map((item) {
                          return ActionChip(
                            label: Text(item, style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppTheme.cardDark,
                            side: const BorderSide(color: AppTheme.borderDark),
                            onPressed: () => setState(() => _itemCtrl.text = item),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('顯示照片編號與流水號'),
                        subtitle: const Text(
                          '關閉後工程看板將隱藏編號標籤（例如 CHK-20261216-001）',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        value: _showSerialNumber,
                        onChanged: (v) => setState(() => _showSerialNumber = v),
                      ),
                      if (_showSerialNumber) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _prefixCtrl,
                                textCapitalization:
                                    TextCapitalization.characters,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: '編號前綴',
                                  hintText: 'CHK',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _counterCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: '目前流水號',
                                  hintText: '1',
                                ),
                              ),
                            ),
                          ],
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('拍完照片後自動遞增流水號'),
                          subtitle: const Text(
                            '格式：前綴-YYYYMMDD-流水號（例如 CHK-20261215-001）',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          value: _autoIncrement,
                          onChanged: (v) => setState(() => _autoIncrement = v),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const _SectionTitle('自訂備註欄位'),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: '備註說明（將直接印在浮水印銘牌上）',
                          hintText: '可填寫樓層、柱號、缺失位置、承商名稱或現場說明...',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _quickNotes.map((note) {
                          return ActionChip(
                            label: Text(note, style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppTheme.cardDark,
                            side: const BorderSide(color: AppTheme.borderDark),
                            onPressed: () {
                              setState(() {
                                if (_noteCtrl.text.trim().isEmpty) {
                                  _noteCtrl.text = note;
                                } else {
                                  _noteCtrl.text = '${_noteCtrl.text.trim()}；$note';
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('地點與 GPS 設定'),
                      const SizedBox(height: 8),
                      AnimatedBuilder(
                        animation: widget.controller,
                        builder: (context, _) {
                          final loc = widget.controller.locationInfo;
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.bgDark,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderDark),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  loc.hasCoordinates
                                      ? Icons.gps_fixed_rounded
                                      : Icons.gps_not_fixed_rounded,
                                  color: loc.hasCoordinates
                                      ? AppTheme.statusSuccess
                                      : AppTheme.safetyAmber,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.address,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        loc.formattedCoordinates,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: '重新抓取 GPS',
                                  onPressed: loc.isLoading
                                      ? null
                                      : widget.controller.refreshLocation,
                                  icon: loc.isLoading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.refresh_rounded),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('顯示 GPS 經緯度座標'),
                        value: _showCoordinates,
                        onChanged: (v) => setState(() => _showCoordinates = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('手動輸入地點（地下室 / 室內無訊號時使用）'),
                        value: _useManualLocation,
                        onChanged: (v) => setState(() => _useManualLocation = v),
                      ),
                      if (_useManualLocation) ...[
                        const SizedBox(height: 6),
                        TextField(
                          controller: _manualLocCtrl,
                          decoration: const InputDecoration(
                            labelText: '自訂地點名稱',
                            hintText: '例如：A棟地下二樓配電室',
                            prefixIcon: Icon(Icons.location_on_rounded),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      const _SectionTitle('公司 LOGO、看板與字體大小'),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppTheme.bgDark,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFEACCA6).withAlpha(110),
                            ),
                          ),
                          child: Image.asset(
                            'assets/images/company_logo.png',
                            height: 28,
                            fit: BoxFit.contain,
                          ),
                        ),
                        title: const Text('在工程看板上顯示公司 LOGO'),
                        value: _showCompanyLogo,
                        onChanged: (v) => setState(() => _showCompanyLogo = v),
                      ),
                      const SizedBox(height: 8),
                      // Live preview box showing boardScale, fontScale, logo & opacity
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF334155), Color(0xFF1E293B)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderDark),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '工程看板即時預覽',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            WatermarkOverlayCard(
                              showEditHint: false,
                              snapshot: WatermarkSnapshot(
                                projectName: _projectCtrl.text.trim().isEmpty
                                    ? '示範工程巡檢專案'
                                    : _projectCtrl.text.trim(),
                                inspectionItem: _itemCtrl.text.trim().isEmpty
                                    ? '現場結構勘驗'
                                    : _itemCtrl.text.trim(),
                                serialNumber: WatermarkConfig(
                                  serialPrefix: _prefixCtrl.text.trim().isEmpty
                                      ? 'CHK'
                                      : _prefixCtrl.text.trim().toUpperCase(),
                                  serialCounter:
                                      int.tryParse(_counterCtrl.text.trim()) ?? 1,
                                ).formattedSerial(DateTime.now()),
                                capturedAt: DateTime.now(),
                                locationAddress: _useManualLocation &&
                                        _manualLocCtrl.text.trim().isNotEmpty
                                    ? _manualLocCtrl.text.trim()
                                    : widget.controller.locationInfo.address,
                                coordinatesText: _showCoordinates
                                    ? widget.controller.locationInfo
                                        .formattedCoordinates
                                    : null,
                                customNote: _noteCtrl.text.trim(),
                                showCompanyLogo: _showCompanyLogo,
                                showSerialNumber: _showSerialNumber,
                                position: _position,
                                backgroundOpacity: _opacity,
                                boardScale: _boardScale,
                                fontScale: _fontScale,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Quick size presets
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ('精簡 (85%)', 0.85, 0.85),
                          ('標準 (100%)', 1.0, 1.0),
                          ('大型 (120%)', 1.2, 1.2),
                        ].map((preset) {
                          final active =
                              (_boardScale - preset.$2).abs() < 0.01 &&
                                  (_fontScale - preset.$3).abs() < 0.01;
                          return ChoiceChip(
                            label: Text(preset.$1,
                                style: const TextStyle(fontSize: 12)),
                            selected: active,
                            selectedColor: AppTheme.safetyAmber.withAlpha(55),
                            side: BorderSide(
                              color: active
                                  ? AppTheme.safetyAmber
                                  : AppTheme.borderDark,
                            ),
                            onSelected: (_) => setState(() {
                              _boardScale = preset.$2;
                              _fontScale = preset.$3;
                            }),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const SizedBox(
                            width: 84,
                            child: Text(
                              '工程看板大小',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: _boardScale,
                              min: 0.70,
                              max: 1.30,
                              divisions: 12,
                              activeColor: AppTheme.safetyAmber,
                              label: '${(_boardScale * 100).round()}%',
                              onChanged: (v) =>
                                  setState(() => _boardScale = v),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              '${(_boardScale * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const SizedBox(
                            width: 84,
                            child: Text(
                              '看板字體大小',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: _fontScale,
                              min: 0.75,
                              max: 1.40,
                              divisions: 13,
                              activeColor: AppTheme.safetyAmber,
                              label: '${(_fontScale * 100).round()}%',
                              onChanged: (v) => setState(() => _fontScale = v),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              '${(_fontScale * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const SizedBox(
                            width: 84,
                            child: Text(
                              '背景不透明度',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: _opacity,
                              min: 0.45,
                              max: 0.95,
                              divisions: 10,
                              activeColor: AppTheme.safetyAmber,
                              label: '${(_opacity * 100).round()}%',
                              onChanged: (v) => setState(() => _opacity = v),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              '${(_opacity * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<WatermarkPosition>(
                        segments: WatermarkPosition.values
                            .map(
                              (p) => ButtonSegment<WatermarkPosition>(
                                value: p,
                                label: Text(p.label, style: const TextStyle(fontSize: 12)),
                              ),
                            )
                            .toList(),
                        selected: {_position},
                        onSelectionChanged: (set) =>
                            setState(() => _position = set.first),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: AppTheme.safetyAmber,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}
