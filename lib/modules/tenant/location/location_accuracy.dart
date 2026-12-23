import '../../../core/services/device_location_service.dart';

/// Broad fixes remain selectable, but do not automatically move the map.
/// This is a UI presentation threshold, not an acceptance limit.
const double broadPreviewAccuracyMetres = 10000;

bool isMapCoordinate(double? latitude, double? longitude) =>
    latitude != null &&
    longitude != null &&
    latitude.isFinite &&
    longitude.isFinite &&
    latitude.abs() <= 85.0511 &&
    longitude.abs() <= 180;

bool hasMapLocation(DeviceLocation? location) =>
    location != null &&
    isMapCoordinate(location.latitude, location.longitude) &&
    location.accuracy.isFinite &&
    location.accuracy > 0;

/// Any valid device estimate can be used as an explicitly chosen reference.
bool isNearbyLocationUsable(DeviceLocation? location) =>
    hasMapLocation(location);

bool isPreciseDeviceLocation(DeviceLocation? location) =>
    location != null &&
    !location.approximatePermission &&
    isReliableDeviceFix(
      latitude: location.latitude,
      longitude: location.longitude,
      accuracy: location.accuracy,
    );

bool needsBroadPreview(DeviceLocation? location) =>
    location != null &&
    hasMapLocation(location) &&
    location.accuracy > broadPreviewAccuracyMetres;

String formatLocationAccuracy(double accuracy) => accuracy >= 1000
    ? '${(accuracy / 1000).toStringAsFixed(1)} km'
    : '${accuracy.round()} m';

double locationMapZoom(DeviceLocation? location) {
  if (location == null || !isNearbyLocationUsable(location)) return 12;
  final accuracy = location.accuracy;
  if (accuracy <= 50) return 17;
  if (accuracy <= 250) return 16;
  if (accuracy <= 1000) return 14;
  if (accuracy <= 5000) return 11;
  if (accuracy <= 20000) return 9;
  if (accuracy <= 100000) return 7;
  if (accuracy <= 500000) return 5;
  return 3;
}
