import 'package:intl/intl.dart';

enum WatermarkPosition {
  bottomLeft('左下角'),
  bottomRight('右下角'),
  topLeft('左上角'),
  topRight('右上角');

  final String label;
  const WatermarkPosition(this.label);

  static WatermarkPosition fromName(String? name) {
    return WatermarkPosition.values.firstWhere(
      (e) => e.name == name,
      orElse: () => WatermarkPosition.bottomLeft,
    );
  }
}

class WatermarkConfig {
  final String projectName;
  final String inspectionItem;
  final String serialPrefix;
  final int serialCounter;
  final bool autoIncrementSerial;
  final String customNote;
  final bool useManualLocation;
  final String manualLocation;
  final bool showCoordinates;
  final bool showCompanyLogo;
  final bool showSerialNumber;
  final WatermarkPosition position;
  final double backgroundOpacity;
  final double boardScale;
  final double fontScale;

  const WatermarkConfig({
    this.projectName = '示範工程巡檢專案',
    this.inspectionItem = '現場結構勘驗',
    this.serialPrefix = 'CHK',
    this.serialCounter = 1,
    this.autoIncrementSerial = true,
    this.customNote = '',
    this.useManualLocation = false,
    this.manualLocation = '',
    this.showCoordinates = true,
    this.showCompanyLogo = true,
    this.showSerialNumber = true,
    this.position = WatermarkPosition.bottomLeft,
    this.backgroundOpacity = 0.78,
    this.boardScale = 1.0,
    this.fontScale = 1.0,
  });

  String formattedSerial(DateTime now) {
    final datePart = DateFormat('yyyyMMdd').format(now);
    final seq = serialCounter.toString().padLeft(3, '0');
    final prefix = serialPrefix.trim().isEmpty ? 'CHK' : serialPrefix.trim();
    return '$prefix-$datePart-$seq';
  }

  WatermarkConfig copyWith({
    String? projectName,
    String? inspectionItem,
    String? serialPrefix,
    int? serialCounter,
    bool? autoIncrementSerial,
    String? customNote,
    bool? useManualLocation,
    String? manualLocation,
    bool? showCoordinates,
    bool? showCompanyLogo,
    bool? showSerialNumber,
    WatermarkPosition? position,
    double? backgroundOpacity,
    double? boardScale,
    double? fontScale,
  }) {
    return WatermarkConfig(
      projectName: projectName ?? this.projectName,
      inspectionItem: inspectionItem ?? this.inspectionItem,
      serialPrefix: serialPrefix ?? this.serialPrefix,
      serialCounter: serialCounter ?? this.serialCounter,
      autoIncrementSerial: autoIncrementSerial ?? this.autoIncrementSerial,
      customNote: customNote ?? this.customNote,
      useManualLocation: useManualLocation ?? this.useManualLocation,
      manualLocation: manualLocation ?? this.manualLocation,
      showCoordinates: showCoordinates ?? this.showCoordinates,
      showCompanyLogo: showCompanyLogo ?? this.showCompanyLogo,
      showSerialNumber: showSerialNumber ?? this.showSerialNumber,
      position: position ?? this.position,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      boardScale: boardScale ?? this.boardScale,
      fontScale: fontScale ?? this.fontScale,
    );
  }

  Map<String, dynamic> toJson() => {
        'projectName': projectName,
        'inspectionItem': inspectionItem,
        'serialPrefix': serialPrefix,
        'serialCounter': serialCounter,
        'autoIncrementSerial': autoIncrementSerial,
        'customNote': customNote,
        'useManualLocation': useManualLocation,
        'manualLocation': manualLocation,
        'showCoordinates': showCoordinates,
        'showCompanyLogo': showCompanyLogo,
        'showSerialNumber': showSerialNumber,
        'position': position.name,
        'backgroundOpacity': backgroundOpacity,
        'boardScale': boardScale,
        'fontScale': fontScale,
      };

  factory WatermarkConfig.fromJson(Map<String, dynamic> json) {
    return WatermarkConfig(
      projectName: (json['projectName'] as String?) ?? '示範工程巡檢專案',
      inspectionItem: (json['inspectionItem'] as String?) ?? '現場結構勘驗',
      serialPrefix: (json['serialPrefix'] as String?) ?? 'CHK',
      serialCounter: (json['serialCounter'] as int?) ?? 1,
      autoIncrementSerial: (json['autoIncrementSerial'] as bool?) ?? true,
      customNote: (json['customNote'] as String?) ?? '',
      useManualLocation: (json['useManualLocation'] as bool?) ?? false,
      manualLocation: (json['manualLocation'] as String?) ?? '',
      showCoordinates: (json['showCoordinates'] as bool?) ?? true,
      showCompanyLogo: (json['showCompanyLogo'] as bool?) ?? true,
      showSerialNumber: (json['showSerialNumber'] as bool?) ?? true,
      position: WatermarkPosition.fromName(json['position'] as String?),
      backgroundOpacity:
          ((json['backgroundOpacity'] as num?) ?? 0.78).toDouble().clamp(0.4, 0.95),
      boardScale:
          ((json['boardScale'] as num?) ?? 1.0).toDouble().clamp(0.7, 1.3),
      fontScale:
          ((json['fontScale'] as num?) ?? 1.0).toDouble().clamp(0.75, 1.4),
    );
  }
}

/// Immutable snapshot of watermark values frozen at the exact moment a photo is taken.
class WatermarkSnapshot {
  final String projectName;
  final String inspectionItem;
  final String serialNumber;
  final DateTime capturedAt;
  final String locationAddress;
  final String? coordinatesText;
  final String customNote;
  final bool showCompanyLogo;
  final bool showSerialNumber;
  final WatermarkPosition position;
  final double backgroundOpacity;
  final double boardScale;
  final double fontScale;

  const WatermarkSnapshot({
    required this.projectName,
    required this.inspectionItem,
    required this.serialNumber,
    required this.capturedAt,
    required this.locationAddress,
    this.coordinatesText,
    required this.customNote,
    this.showCompanyLogo = true,
    this.showSerialNumber = true,
    required this.position,
    required this.backgroundOpacity,
    this.boardScale = 1.0,
    this.fontScale = 1.0,
  });

  String get formattedDateTime {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final weekday = weekdays[capturedAt.weekday - 1];
    final base = DateFormat('yyyy/MM/dd HH:mm:ss').format(capturedAt);
    return '$base (週$weekday)';
  }
}
