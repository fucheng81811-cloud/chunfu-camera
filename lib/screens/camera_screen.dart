import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/watermark_config.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/watermark_editor_sheet.dart';
import '../widgets/watermark_overlay_card.dart';
import 'cloud_settings_screen.dart';
import 'gallery_screen.dart';

class CameraScreen extends StatefulWidget {
  final AppController controller;

  const CameraScreen({super.key, required this.controller});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  CameraController? _cameraController;
  FlashMode _flashMode = FlashMode.auto;

  bool _isInitializingCamera = true;
  bool _isCapturing = false;
  String? _cameraError;

  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  Offset? _focusPoint;
  Timer? _focusHideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _focusHideTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      cam.dispose();
      _cameraController = null;
    } else if (state == AppLifecycleState.resumed) {
      _startCamera(_selectedCameraIndex);
    }
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializingCamera = true;
      _cameraError = null;
    });

    final camStatus = await Permission.camera.request();
    if (!camStatus.isGranted) {
      if (mounted) {
        setState(() {
          _isInitializingCamera = false;
          _cameraError = '未取得相機權限，請開啟權限以使用工程浮水印相機。';
        });
      }
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() {
          _isInitializingCamera = false;
          _cameraError = '此裝置未偵測到可用相機鏡頭。';
        });
        return;
      }

      // Prefer back camera by default
      final backIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _selectedCameraIndex = backIdx >= 0 ? backIdx : 0;
      await _startCamera(_selectedCameraIndex);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializingCamera = false;
          _cameraError = '相機初始化失敗：$e';
        });
      }
    }
  }

  Future<void> _startCamera(int index) async {
    if (_cameras.isEmpty) return;

    final previous = _cameraController;
    _cameraController = null;
    await previous?.dispose();

    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.veryHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {
        // Front cameras or some devices don't support flash
      }
      if (mounted) {
        setState(() {
          _cameraController = controller;
          _isInitializingCamera = false;
          _cameraError = null;
        });
      }
    } catch (e) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _isInitializingCamera = false;
          _cameraError = '無法啟動鏡頭：$e';
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isCapturing) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    setState(() => _isInitializingCamera = true);
    await _startCamera(_selectedCameraIndex);
  }

  Future<void> _cycleFlashMode() async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized) return;

    const order = [
      FlashMode.auto,
      FlashMode.always,
      FlashMode.off,
      FlashMode.torch,
    ];
    final nextMode = order[(order.indexOf(_flashMode) + 1) % order.length];
    try {
      await cam.setFlashMode(nextMode);
      if (mounted) setState(() => _flashMode = nextMode);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('目前鏡頭不支援切換閃光燈')),
        );
      }
    }
  }

  Future<void> _onTapFocus(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized) return;

    final dx = (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0);
    final dy = (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0);

    setState(() => _focusPoint = details.localPosition);
    _focusHideTimer?.cancel();
    _focusHideTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _focusPoint = null);
    });

    try {
      await cam.setFocusPoint(Offset(dx, dy));
      await cam.setExposurePoint(Offset(dx, dy));
    } catch (_) {
      // Ignore on unsupported camera hardware
    }
  }

  Future<void> _capturePhoto() async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized || _isCapturing) return;

    setState(() => _isCapturing = true);
    try {
      final rawFile = await cam.takePicture();
      final rawBytes = await rawFile.readAsBytes();

      final saved = await widget.controller.processAndSaveCapturedPhoto(rawBytes);

      // Remove temporary camera cache file
      try {
        await File(rawFile.path).delete();
      } catch (_) {}

      if (mounted) {
        final cloudNote = widget.controller.cloudSettings.enabled &&
                widget.controller.cloudSettings.autoUploadAfterCapture
            ? '，已加入雲端自動上傳'
            : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('已儲存 ${saved.serialNumber}$cloudNote'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.statusError,
            content: Text('拍攝或繪製浮水印失敗：$e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  IconData _flashIcon() {
    switch (_flashMode) {
      case FlashMode.auto:
        return Icons.flash_auto_rounded;
      case FlashMode.always:
        return Icons.flash_on_rounded;
      case FlashMode.torch:
        return Icons.flashlight_on_rounded;
      case FlashMode.off:
        return Icons.flash_off_rounded;
    }
  }

  Alignment _alignmentForPosition(WatermarkPosition position) {
    switch (position) {
      case WatermarkPosition.bottomLeft:
        return Alignment.bottomLeft;
      case WatermarkPosition.bottomRight:
        return Alignment.bottomRight;
      case WatermarkPosition.topLeft:
        return Alignment.topLeft;
      case WatermarkPosition.topRight:
        return Alignment.topRight;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final cfg = widget.controller.watermarkConfig;
        final loc = widget.controller.locationInfo;
        final cloud = widget.controller.cloudSettings;
        final pendingCount = widget.controller.pendingOrFailedCount;
        final latestPhoto = widget.controller.photos.isNotEmpty
            ? widget.controller.photos.first
            : null;

        final liveSnapshot = WatermarkSnapshot(
          projectName: cfg.projectName,
          inspectionItem: cfg.inspectionItem,
          serialNumber: cfg.formattedSerial(_now),
          capturedAt: _now,
          locationAddress: widget.controller.effectiveLocationText,
          coordinatesText: widget.controller.effectiveCoordinatesText,
          customNote: cfg.customNote,
          showCompanyLogo: cfg.showCompanyLogo,
          showSerialNumber: cfg.showSerialNumber,
          position: cfg.position,
          backgroundOpacity: cfg.backgroundOpacity,
          boardScale: cfg.boardScale,
          fontScale: cfg.fontScale,
        );

        return Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Column(
              children: [
                // Top Tactical Control Bar
                Container(
                  color: AppTheme.bgDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: '閃光燈模式',
                        onPressed: _cycleFlashMode,
                        icon: Icon(_flashIcon(), color: AppTheme.textPrimary),
                      ),
                      const SizedBox(width: 4),
                      // Live GPS Pill
                      Expanded(
                        child: InkWell(
                          onTap: widget.controller.refreshLocation,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceDark,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppTheme.borderDark),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (loc.isLoading)
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.safetyAmber,
                                    ),
                                  )
                                else
                                  Icon(
                                    loc.hasCoordinates
                                        ? Icons.gps_fixed_rounded
                                        : Icons.location_off_rounded,
                                    size: 15,
                                    color: loc.hasCoordinates
                                        ? AppTheme.statusSuccess
                                        : AppTheme.safetyAmber,
                                  ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    widget.controller.effectiveLocationText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Cloud Settings Button with status indicator
                      InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CloudSettingsScreen(
                                controller: widget.controller,
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: cloud.enabled && cloud.isConfigured
                                ? AppTheme.statusSuccess.withAlpha(35)
                                : AppTheme.surfaceDark,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: cloud.enabled && cloud.isConfigured
                                  ? AppTheme.statusSuccess.withAlpha(140)
                                  : AppTheme.borderDark,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                cloud.enabled && cloud.isConfigured
                                    ? Icons.cloud_done_rounded
                                    : Icons.cloud_off_rounded,
                                size: 16,
                                color: cloud.enabled && cloud.isConfigured
                                    ? AppTheme.statusSuccess
                                    : AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                cloud.enabled && cloud.isConfigured
                                    ? 'NAS/雲端'
                                    : '雲端設定',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: cloud.enabled && cloud.isConfigured
                                      ? AppTheme.statusSuccess
                                      : AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Viewfinder + Live Engineering Nameplate Overlay
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            onTapDown: (d) => _onTapFocus(d, constraints),
                            child: _buildCameraPreview(),
                          ),
                          if (_focusPoint != null)
                            Positioned(
                              left: _focusPoint!.dx - 32,
                              top: _focusPoint!.dy - 32,
                              child: IgnorePointer(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: AppTheme.safetyAmber,
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          // Live Engineering Nameplate Preview
                          Align(
                            alignment: _alignmentForPosition(cfg.position),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: WatermarkOverlayCard(
                                snapshot: liveSnapshot,
                                onTap: () => WatermarkEditorSheet.show(
                                  context,
                                  widget.controller,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Bottom Capture Deck
                Container(
                  color: AppTheme.bgDark,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Left: Inspection Gallery Thumbnail
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => GalleryScreen(
                                controller: widget.controller,
                              ),
                            ),
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: AppTheme.cardDark,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppTheme.borderDark,
                                  width: 1.5,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: latestPhoto != null &&
                                      File(latestPhoto.localFilePath)
                                          .existsSync()
                                  ? Image.file(
                                      File(latestPhoto.localFilePath),
                                      fit: BoxFit.cover,
                                    )
                                  : const Icon(
                                      Icons.photo_library_rounded,
                                      color: AppTheme.textSecondary,
                                    ),
                            ),
                            if (pendingCount > 0)
                              Positioned(
                                right: -6,
                                top: -6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.safetyAmber,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$pendingCount',
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Center: High-Contrast Shutter Button
                      GestureDetector(
                        onTap: _isCapturing ? null : _capturePhoto,
                        child: Container(
                          width: 76,
                          height: 76,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.safetyAmber,
                              width: 3.5,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isCapturing
                                  ? AppTheme.safetyAmber.withAlpha(150)
                                  : Colors.white,
                            ),
                            child: _isCapturing
                                ? const Center(
                                    child: SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 3,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    color: Color(0xFF0F172A),
                                    size: 32,
                                  ),
                          ),
                        ),
                      ),

                      // Right: Watermark Edit + Switch Lens
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.filledTonal(
                            tooltip: '編輯浮水印欄位與備註',
                            style: IconButton.styleFrom(
                              backgroundColor: AppTheme.cardDark,
                              foregroundColor: AppTheme.safetyAmber,
                            ),
                            onPressed: () => WatermarkEditorSheet.show(
                              context,
                              widget.controller,
                            ),
                            icon: const Icon(Icons.edit_note_rounded),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: '切換前後鏡頭',
                            style: IconButton.styleFrom(
                              backgroundColor: AppTheme.cardDark,
                              foregroundColor: AppTheme.textPrimary,
                            ),
                            onPressed: _cameras.length > 1 ? _switchCamera : null,
                            icon: const Icon(Icons.cameraswitch_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCameraPreview() {
    if (_isInitializingCamera) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppTheme.safetyAmber),
            SizedBox(height: 12),
            Text(
              '正在啟動工程相機...',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_cameraError != null || _cameraController == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_rounded,
                size: 52,
                color: AppTheme.safetyAmber,
              ),
              const SizedBox(height: 12),
              Text(
                _cameraError ?? '相機未就緒',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: _initCamera,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('重新嘗試'),
                  ),
                  OutlinedButton.icon(
                    onPressed: openAppSettings,
                    icon: const Icon(Icons.settings_rounded),
                    label: const Text('開啟權限設定'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: CameraPreview(_cameraController!),
    );
  }
}
