class LocationInfo {
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final String address;
  final DateTime fetchedAt;
  final bool isLoading;
  final String? errorMessage;

  const LocationInfo({
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    required this.address,
    required this.fetchedAt,
    this.isLoading = false,
    this.errorMessage,
  });

  factory LocationInfo.loading() {
    return LocationInfo(
      address: '正在取得 GPS 定位...',
      fetchedAt: DateTime.now(),
      isLoading: true,
    );
  }

  factory LocationInfo.error(String message) {
    return LocationInfo(
      address: '定位失敗（可手動輸入地點）',
      fetchedAt: DateTime.now(),
      isLoading: false,
      errorMessage: message,
    );
  }

  bool get hasCoordinates => latitude != null && longitude != null;

  String get formattedCoordinates {
    if (!hasCoordinates) return '無 GPS 座標';
    final latDir = latitude! >= 0 ? 'N' : 'S';
    final lngDir = longitude! >= 0 ? 'E' : 'W';
    final accText = accuracyMeters != null
        ? ' (±${accuracyMeters!.toStringAsFixed(0)}m)'
        : '';
    return '${latitude!.abs().toStringAsFixed(6)}°$latDir, '
        '${longitude!.abs().toStringAsFixed(6)}°$lngDir$accText';
  }
}
