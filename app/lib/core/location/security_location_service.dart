import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

enum LocationPermissionState { granted, denied, permanentlyDenied }

class SecurityLocationSnapshot {
  const SecurityLocationSnapshot({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.provider,
    this.locality,
    this.deviceInfo,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final String? provider;
  final String? locality;
  final String? deviceInfo;
  final DateTime capturedAt;
}

abstract class SecurityLocationService {
  Future<LocationPermissionState> checkPermission();
  Future<LocationPermissionState> requestPermission();
  Future<SecurityLocationSnapshot?> captureLocation({
    bool requestIfNeeded = true,
  });
  Future<void> openLocationSettings();
}

class AndroidSecurityLocationService implements SecurityLocationService {
  static const MethodChannel _channel = MethodChannel('in.ubtpay.app/location');

  LocationPermissionState _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return LocationPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return LocationPermissionState.permanentlyDenied;
    }
    return LocationPermissionState.denied;
  }

  @override
  Future<LocationPermissionState> checkPermission() async {
    try {
      return _mapStatus(await Permission.locationWhenInUse.status);
    } catch (_) {
      return LocationPermissionState.denied;
    }
  }

  @override
  Future<LocationPermissionState> requestPermission() async {
    try {
      return _mapStatus(await Permission.locationWhenInUse.request());
    } catch (_) {
      return LocationPermissionState.denied;
    }
  }

  @override
  Future<void> openLocationSettings() async {
    try {
      await openAppSettings();
    } catch (_) {}
  }

  @override
  Future<SecurityLocationSnapshot?> captureLocation({
    bool requestIfNeeded = true,
  }) async {
    var perm = await checkPermission();
    if (perm == LocationPermissionState.denied && requestIfNeeded) {
      perm = await requestPermission();
    }
    if (perm != LocationPermissionState.granted) {
      return null;
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getSecurityLocation',
      );
      if (raw == null) return null;
      final lat = (raw['latitude'] as num?)?.toDouble();
      final lng = (raw['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
        return null;
      }
      return SecurityLocationSnapshot(
        latitude: lat,
        longitude: lng,
        accuracyMeters: (raw['accuracyMeters'] as num?)?.toDouble(),
        provider: raw['provider'] as String?,
        locality: raw['locality'] as String?,
        deviceInfo: raw['deviceInfo'] as String?,
        capturedAt:
            DateTime.tryParse((raw['capturedAt'] as String?) ?? '') ??
            DateTime.now(),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }
}

class NoopSecurityLocationService implements SecurityLocationService {
  @override
  Future<LocationPermissionState> checkPermission() async =>
      LocationPermissionState.denied;

  @override
  Future<LocationPermissionState> requestPermission() async =>
      LocationPermissionState.denied;

  @override
  Future<SecurityLocationSnapshot?> captureLocation({
    bool requestIfNeeded = true,
  }) async => null;

  @override
  Future<void> openLocationSettings() async {}
}
