import 'dart:async';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/location_info.dart';

class LocationService {
  final Geocoding _geocoding = Geocoding();

  /// Requests location permission if needed and resolves both GPS coordinates
  /// and a human-readable street address (reverse geocoding).
  Future<LocationInfo> fetchCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationInfo.error('裝置定位服務未開啟，請先啟用 GPS');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return LocationInfo.error('未授權定位權限，請允許存取位置');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return LocationInfo.error('定位權限已永久拒絕，請至系統設定開啟');
    }

    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } on TimeoutException {
      position = await Geolocator.getLastKnownPosition();
    } catch (_) {
      position = await Geolocator.getLastKnownPosition();
    }

    if (position == null) {
      return LocationInfo.error('無法取得 GPS 訊號（請移至開闊處或手動輸入地點）');
    }

    final address = await _reverseGeocode(position.latitude, position.longitude);
    return LocationInfo(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
      address: address,
      fetchedAt: DateTime.now(),
    );
  }

  Future<String> _reverseGeocode(double lat, double lng) async {
    try {
      final placemarks = await _geocoding
          .placemarkFromCoordinates(lat, lng)
          .timeout(const Duration(seconds: 6));
      if (placemarks.isNotEmpty) {
        final formatted = formatPlacemark(placemarks.first);
        if (formatted.isNotEmpty) return formatted;
      }
    } catch (_) {
      // Offline or geocoding service unreachable; fall back to coordinates.
    }
    return '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
  }

  /// Formats a [Placemark] into a natural Traditional Chinese / Asian address order
  /// (Administrative Area -> Locality/SubLocality -> Street/Thoroughfare).
  static String formatPlacemark(Placemark place) {
    final parts = <String>[];
    void addUnique(String? value) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) return;
      if (parts.any((existing) => existing.contains(v) || v.contains(existing))) {
        return;
      }
      parts.add(v);
    }

    addUnique(place.administrativeArea);
    addUnique(place.subAdministrativeArea);
    addUnique(place.locality);
    addUnique(place.subLocality);
    addUnique(place.thoroughfare);
    addUnique(place.subThoroughfare);

    if (parts.isEmpty) {
      addUnique(place.street);
      addUnique(place.name);
    }

    return parts.join('');
  }
}
