import '../../../core/services/device_location_service.dart';

/// Product threshold for nearby search, not a guarantee of GPS precision.
const double maxNearbyAccuracyMetres = 1000;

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
    location.accuracy >= 0;

bool isNearbyLocationUsable(DeviceLocation? location) =>
    location != null &&
    hasMapLocation(location) &&
    location.accuracy <= maxNearbyAccuracyMetres;

String formatLocationAccuracy(double accuracy) => accuracy >= 1000
    ? '${(accuracy / 1000).toStringAsFixed(1)} km'
    : '${accuracy.round()} m';

double locationMapZoom(DeviceLocation? location) {
  if (location == null || !hasMapLocation(location)) return 12;
  final accuracy = location.accuracy;
  if (accuracy <= 50) return 16;
  if (accuracy <= 250) return 15;
  if (accuracy <= 1000) return 13;
  if (accuracy <= 10000) return 10;
  if (accuracy <= 50000) return 8;
  return 6;
}
